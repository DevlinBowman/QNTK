-- Keep an authored action and its alternative prices on a single contract.
-- Each method gets its own admission checks but forwards the same work layout.
local sequence=require("lua.sequence")
local payment=require("lua.standard.payment.costs.bindings")
local M={}

local function alternatives(spec)
    local choices=sequence(spec.alternatives,"payment methods")
    assert(not spec.costs and #choices>1,"expected exclusive cost alternatives")
    local seen={}
    for _,method in ipairs(choices) do
        assert(type(method.id)=="string" and method.id~="" and not seen[method.id],"invalid cost option")
        seen[method.id]=true
    end
    return choices
end

function M.link(scope,spec,types)
    if not spec.alternatives then
        if spec.costs then return payment.link(scope,spec.costs,types) end
        return
    end
    local choices=alternatives(spec)
    local methods={}
    for i,method in ipairs(choices) do
        local costs=payment.link(scope,method.costs,types,nil,method.id)
        for _,term in ipairs(costs) do
            assert(not term.bind and not term.targetField,"expected fixed methods without input bindings")
        end
        methods[i]={id=method.id,costs=costs}
    end
    return nil,methods
end

local function commit(spec,plan,slots,intent,policy)
    local request={proc=spec.procedure,profile=spec.profile,plan=plan,payment=plan.payment,
        slots=slots,intent=intent}
    for key,value in pairs(spec.request or {}) do
        assert(request[key]==nil and key~="payment","reserved request term "..key)
        request[key]=value
    end
    return policy(request)
end

local function variant(name,spec,method,policy)
    local row={route=name,costs=method.costs or {},method=method.id}
    for k,v in pairs(spec.data or {}) do
        assert(row[k]==nil and k~="methods","reserved declaration key "..k)
        row[k]=v
    end
    local plan=spec.plan
    if type(plan)=="function" then plan=plan(row.costs) end
    plan:install{
        owner=plan.payment and plan.payment.declaration,
        definitions=spec.definitions,params=spec.params,record=row,route=name,requires=spec.requires,
        context=spec.context,project=spec.project,
        commit=function(slots,intent) return commit(spec,plan,slots,intent,policy) end,
    }
    local key=name..".commit"
    local records=spec.records.Declaration
    assert(not records[key],"duplicate declaration "..key)
    records[key]={procedure=spec.procedure}
    return row,plan
end

function M.install(name,spec,policy)
    assert(spec.procedure and spec.profile,"missing declaration procedure or profile")
    if spec.alternatives then
        assert(not spec.costs and type(spec.plan)=="function","expected a plan for each method")
    end
    spec.records.Declaration=spec.records.Declaration or {}
    if not next(spec.records.Declaration) then
        local library=require("lua.standard.declaration.evidence").library()
        for _,def in ipairs(library.definitions) do table.insert(spec.definitions,def) end
    end
    local methods=spec.alternatives and alternatives(spec) or {{costs=spec.costs}}
    local row,plan=variant(name,spec,methods[1],policy)
    if #methods==1 then return row,plan end
    local signature,_,work=plan:resolution()
    row.methods={}
    for i=2,#methods do
        local other,alternative=variant(name..".method."..i,spec,methods[i],policy)
        local effect,_,params=alternative:resolution()
        assert(signature==effect and work==params,"incompatible work for "..other.route)
        row.methods[#row.methods+1]=other
    end
    return row,plan
end
function M.publish(records,key,row,identity)
    local id=tostring(key)
    assert(not records[id],"duplicate declaration "..id)
    local function describe(record)
        record.key=key
        for name,value in pairs(identity) do record[name]=value end
    end
    describe(row)
    for _,method in ipairs(row.methods or {}) do describe(method) end
    records[id]=row
end
return M
