-- A finite input comes from a typed query over earlier bindings or an
-- ordered option set. The Action carries the serializable source contract.
local symbol=require("lua.symbol")
local inputs=require("lua.inputs")
local options=require("lua.standard.authoring.options")
local sequence=require("lua.sequence")
local a=require("lua.author")
local unpackValues=table.unpack or rawget(_G,"unpack")
local M={}

local function dependencies(path,query,result,prior)
    assert(symbol.is(query,"Query") and query.returns==result and type(query.params)=="string",
        path.." expected a typed "..result.." query")
    local keys={}
    for name,kind in inputs.signature(query.params) do
        local input=assert(prior[name],path.." missing or forward dependency "..name)
        assert(input.kind==kind,path.." incompatible dependency "..name)
        keys[#keys+1]=input.index
    end
    return keys
end

local function normalize(owner,item,prior,index)
    local key=item.name
    assert(type(key)=="string" and key:match("^[%a_][%w_]*$"),owner.." invalid parameter")
    local path=owner.."."..key
    assert(not prior[key],path.." duplicate input")
    for k in pairs(item) do
        assert(k=="name" or k=="query" or k=="options" or k=="when" or k=="otherwise" or k=="reason" or k=="accepts",
            path.." unknown domain field "..tostring(k))
    end
    assert((item.query~=nil)~=(item.options~=nil),path.." expected exactly one finite input source")
    local slot={name=key,index=index,reason=item.reason}
    if item.query~=nil then
        assert(item.when==nil and item.otherwise==nil,path.." put reference conditions in the source query")
        slot.kind,slot.query="ref",item.query
        slot.keys=dependencies(path,item.query,"list",prior)
        if item.accepts~=nil then
            local prefix={}
            for name,earlier in pairs(prior) do prefix[earlier.index]=name..":"..earlier.kind end
            local available=symbol.snapshot(prior)
            available[key]=slot
            slot.accepts=item.accepts
            slot.dependencies=dependencies(path,item.accepts,"bool",available)
            slot.filtered=symbol.define("Query",path..".choices",{params=table.concat(prefix," "),returns="list"})
        end
    else
        assert(item.accepts==nil,path.." expected a reference source for accepts")
        slot.kind="int"
        assert(type(item.options)=="table" and type(item.options.values)=="function",path.." expected finite options")
        slot.values=options(item.options:values()):values()
        assert((item.when==nil)==(item.otherwise==nil),path.." conditional choices need a fallback")
        if item.when~=nil then
            slot.keys=dependencies(path,item.when,"bool",prior)
            slot.when=item.when
            slot.otherwise=options({item.otherwise}):values()[1]
        end
    end
    return slot
end

function M.action(name,domains,contract)
    local spec=symbol.snapshot(contract or {})
    assert(spec.params==nil and spec.domain==nil,name.." domains supply their own signature")
    local params,prior={},{}
    assert(spec.choices==nil,name.." domains supply their choice queries")
    spec.domain,spec.choices={},{}
    for i,item in ipairs(sequence(domains,name.." domains")) do
        local slot=normalize(name,item,prior,i)
        prior[slot.name],spec.domain[i]=slot,slot
        if slot.query then spec.choices[slot.name]=slot.filtered or slot.query end
        params[i]=slot.name..":"..slot.kind
    end
    spec.params=table.concat(params," ")
    assert(spec.admitted==nil,name.." generates the admission query")
    spec.admitted=symbol.define("Query",name..".admitted",{params=spec.params,returns="bool"})
    if spec.completion~=nil then
        local q=spec.completion
        assert(symbol.is(q,"Query") and q.params=="" and q.returns=="bool",name.." expected a completion query")
    end
    if spec.operation==nil then spec.operation=symbol.define("Operation",name..".execute") end
    assert(symbol.is(spec.operation,"Operation"),name.." expected a synchronous operation")
    assert(spec.gate==nil,name.." admission supplies its dependencies")
    if spec.admission~=nil then spec.gate=dependencies(name,spec.admission,"bool",prior) end
    return symbol.define("Action",name,spec)
end

function M.project(keys,values)
    local args={}
    for i,key in ipairs(keys) do args[i]=values[key] end
    return args
end

function M.read(query,keys,values)
    return query(unpackValues(M.project(keys,values)))
end

-- The same target request traversal handles a full route and a lazy tree.
function M.inputs(action,session,actor)
    assert(session:defines(action),"uninstalled action "..action.id)
    assert(action.domain,action.id.." has no finite domains")
    local rows={}
    for i,slot in ipairs(action.domain) do
        rows[i]={name=slot.name,values=function(args)
            if slot.filtered then return session:query_items(actor,slot.filtered,args) end
            if slot.query then return session:query_items(actor,slot.query,M.project(slot.keys,args)) end
            if slot.when and session:query(actor,slot.when,M.project(slot.keys,args))==0 then
                return {slot.otherwise}
            end
            return slot.values
        end}
    end
    return rows
end

function M.accepts(slot,values,value)
    if slot.query then return a.contains(M.read(slot.query,slot.keys,values),value) end
    local test=options(slot.values):test(value)
    if not slot.when then return test end
    local enabled=M.read(slot.when,slot.keys,values)
    return a.either(a.both(enabled,test),a.both(a.negate(enabled),a.eq(value,slot.otherwise)))
end

return M
