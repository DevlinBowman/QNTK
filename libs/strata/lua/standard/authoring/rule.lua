-- Declare a conditional fact about an operation's inputs and entry state.
-- Compile to the operation's own checked application, before its first write.
local a = require("lua.author")
local S = require("lua.symbol")
local D = require("lua.standard.definition")
local args = require("lua.authoring.arguments")
local order = require("lua.standard.symbols.order")
local signature = require("lua.inputs").signature
local Rule = {}

function Rule.define(name)
    return args.call(name,function(spec)
        for key in pairs(spec) do
            assert(key=="on" or key=="when" or key=="publish" or key=="fields",
                "unknown rule field "..tostring(key))
        end
        assert(S.is(spec.on,"Operation") or S.is(spec.on,"Action"),"expected operation for "..name)
        assert(spec.when~=nil,"missing condition for "..name)
        assert(type(spec.publish)=="string" and spec.publish~="","missing fact name for "..name)
        assert(type(spec.fields)=="table","missing fact fields for "..name)
        return S.define("Rule",name,{
            on=spec.on,when=spec.when,fields=spec.fields,publish=S.define("Fact",spec.publish),
        })
    end)
end

local function projectedType(expr,inputs,fields,label)
    assert(type(expr)=="table",label.." requires an argument or field read")
    if expr.op=="arg" then return assert(inputs[expr.name],label.." unknown argument "..expr.name) end
    assert(expr.op=="get",label.." requires an argument or field read")
    local key = S.name(expr.name,"Field")
    return assert(fields[key],label.." unknown field "..key)
end

local function projection(rule,operation,fields)
    local inputs,params = {},{}
    for name,kind in signature(operation.params) do inputs[name]=kind end
    local columns = rule.fields
    for i,key in ipairs(order(columns)) do
        assert(type(key)=="string" and key:match("^[%a_][%w_]*$"),"invalid fact field on "..rule.id)
        local kind = projectedType(columns[key],inputs,fields,rule.id.."."..key)
        params[i] = key..":"..kind
    end
    local fact = D.fact(rule.publish,table.concat(params," "))
    return fact,D.emit(fact,columns)
end

local function attach(scope,rule,operation,fields)
    local fact,emit = projection(rule,operation,fields)
    local site = "entry."..rule.name
    local bind = scope:application(site,rule,{role="entry"})
    bind(site,"entry")
    scope:arguments(site)
    local part = scope:lower({test=rule.when,fact=emit},site)
    return fact,a.when(part.test,{part.fact})
end

local function install(graph,book,def,entries,fields)
    assert(def.kind=="procedure" or def.kind=="command","expected mutable operation "..def.name)
    assert(not def.reduction and not def.intervention,"expected a single ordinary body for "..def.name)
    local copy,body = {},{}
    for k,v in pairs(def) do copy[k]=v end
    local scope = graph:scope(def.declaration)
    for _,rule in ipairs(entries) do
        local fact,step = attach(scope,rule,def,fields)
        book.definitions[#book.definitions+1]=fact
        body[#body+1]=step
    end
    for _,step in ipairs(def.body) do body[#body+1]=step end
    copy.body=body
    return copy
end

-- Work on the assembled copy so compiling twice never edits the supplied
-- operations or reuses a prior game's application proofs.
function Rule.compile(graph,book)
    local groups,remaining,fields={},{},{}
    for _,rule in ipairs(book.rules) do
        if S.is(rule,"Rule") then
            local owner=rule.on
            assert(S.is(owner),"unbound rule "..rule.id)
            groups[owner]=groups[owner] or {}
            table.insert(groups[owner],rule)
        else
            remaining[#remaining+1]=rule
        end
    end
    if not next(groups) then return end
    book.rules=remaining
    for _,field in ipairs(book.fields) do fields[S.name(field[1],"Field")]=field[2] end
    for i,def in ipairs(book.definitions) do
        local group=groups[def.declaration]
        if group and def.name==def.declaration.name then
            book.definitions[i]=install(graph,book,def,group,fields)
            groups[def.declaration]=nil
        end
    end
    local missing=next(groups)
    if missing then error("missing operation for "..groups[missing][1].id..": "..missing.id) end
end

return args.exports("Rule.",Rule)
