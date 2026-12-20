-- Generate only projections justified by the final book. The restricted
-- program can invoke a typed adapter but cannot inspect arbitrary history.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.consequences")
local Symbol=require("lua.symbol")
local unpackValues=table.unpack or rawget(_G,"unpack")

local function invokeAction(action)
    local args={}
    for i,key in ipairs(D.parameters(action.params)) do args[i]=a.arg(key) end
    local call=a.invoke(action.name,unpackValues(args))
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
local function invocation(index,inputs,reason)
    local call=inputs and inputs[1]
    assert(type(call)=="table" and call.op=="call" and #inputs==1 and type(call.inputs)=="table",reason)
    Symbol.target(index.owners,call)
    return call
end

local function capture(index,node,inputs)
    local call=invocation(index,inputs,"expected one captured action")
    local action=C.action(index,call.name)
    local name=key("run",action.name)
    local receipt=a.var("capture.receipt")
    local body={
        a.let("capture.receipt",a.opening()),invokeAction(action),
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

    local source = {action = action.name, event = event, distinct = distinct, role = node.distinctRole}
    return D.admit(query, {check}), inputs, source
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

local function collect(spec)
    local receipt,position=a.var("measure.receipt"),a.var("measure.fact")
    local amount=a.event_arg(spec.event,position,spec.quantity)
    local add=a.assign("measure.sum",a.add(a.var("measure.sum"),amount))
    if spec.target then
        local subject=a.event_arg(spec.event,position,spec.target)
        add=a.when(a.eq(subject,a.arg(spec.subject)),{add})
    end
    return a.results(spec.action.name,"measure.receipt",a.anchor(),a.cursor(),{
        a.each(a.outcomes(spec.event,receipt),"measure.fact",{add}),
    })
end

local function measure(index,node,inputs)
    local call=invocation(index,inputs,"expected one measured call")
    local spec=C.resolve(index,call.name,node.name,node.member)
    local filter=node.member and "by."..node.member or "total"
    local action,event=spec.action.name,spec.event
    local name=table.concat({"Measured",#action,action,#event,event,filter},".")
    local body={a.let("measure.sum",0),invokeAction(spec.action),collect(spec)}

    local procedure = D.procedure(name, spec.action.params, body, "int", a.var("measure.sum"))
    -- Keep the resolved projection without retaining the entire mutable definition.
    spec.action = action
    return procedure, call.inputs, spec
end

return {
    measure=measure,
    capture_action=capture,
    captured_result=result,
    captured_facts=facts,
    outcome_field=field,
    outcome_role=field,
}
