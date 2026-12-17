-- Generate only projections justified by the final book. The restricted
-- program can invoke a typed adapter but cannot inspect arbitrary history.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.consequences")
local Symbol=require("lua.symbol")
local M={}

function M.call(action)
    local args={}
    for i,key in ipairs(D.parameters(action.params)) do args[i]=a.arg(key) end
    local call=a.invoke(action.name,unpack(args))
    if action.result and action.result~="void" then return a.discard(call) end
    return call
end

local function member(fact,key)
    for _,value in ipairs(fact.context) do
        if value.name==key then return value end
    end
    error("no public field "..fact.name.."."..tostring(key))
end

-- Length-prefix variable parts so dotted names remain distinct.
local function key(kind,name,field)
    return table.concat({"Capture",kind,#name,name,field or "all"},".")
end

-- Both capture and measurement wrap one author invocation. Reject malformed
-- operands before looking up a declaration or building a private adapter.
function M.invocation(index,inputs,reason)
    local call=inputs and inputs[1]
    assert(type(call)=="table" and call.op=="call" and #inputs==1 and type(call.inputs)=="table",reason)
    Symbol.target(index.owners,call)
    return call
end

local function capture(index,node,inputs)
    local call=M.invocation(index,inputs,"expected one captured action")
    local action=C.action(index,call.name)
    local name=key("run",action.name)
    local receipt=a.var("capture.receipt")
    local body={
        a.let("capture.receipt",a.opening()),M.call(action),
        a.results(action.name,"capture.child",a.anchor(),a.cursor(),{
            a.assign("capture.receipt",a.var("capture.child")),
        }),
    }
    return D.procedure(name,action.params,body,"event",receipt),call.inputs
end

local position=a.arg("position")

local function result(index,node,inputs)
    local action=C.action(index,node.name)
    assert(action.result and action.result~="void",action.name.." has no return value")
    local name=key("result",action.name)
    return D.query(name,"position:event",action.result,a.event_result(action.name,position)),inputs
end

local function facts(index,node,inputs)
    local action=C.action(index,node.name)
    local event=C.fact(index,node.member).name
    local fact=assert(index.produces(action.name)[event],action.name.." has no public consequence "..event)
    local distinct=node.distinct
    if node.distinctRole then distinct=assert(C.field(fact.context,event,node.distinctRole)) end
    if distinct~=nil then member(fact,distinct) end
    local name=key("facts",action.name,key("by",event,distinct and "field."..distinct))
    local query=D.query(name,"position:event","event_list",a.outcomes(event,position,distinct))
    local check=a.guard(a.is_event(action.name,position),"expected completion of "..action.name)
    return D.admit(query,{check}),inputs
end

local function field(index,node,inputs)
    local fact=C.fact(index,node.name)
    local label=node.member
    if node.op=="outcome_role" then label=assert(C.field(fact.context,fact.name,label)) end
    local selected=member(fact,label)
    local name=key("read",fact.name,selected.name)
    local query=D.query(name,"position:event",selected.type,a.event_arg(fact.name,position,selected.name))
    return D.admit(query,{a.guard(a.is_event(fact.name,position),"expected occurrence of "..fact.name)}),inputs
end

M.handlers={capture_action=capture,captured_result=result,captured_facts=facts,
    outcome_field=field,outcome_role=field}
return M
