-- Lower only flat, statically bounded reductions. Dynamic predicates and linked intervals keep their evidence loop.
local a=require("lua.author")
local M={}

local function label(key)
    if not key then return "" end
    local name=type(key)=="table" and key.name or key
    assert(type(name)=="string" and name:match("^[%w_.]+$"),"invalid history operand")
    return name
end

function M.expression(event,method,key,match,period,amount)
    if period and (period.openingKey or period.closing or not period.first) then return end
    -- Do not hoist an expression that could fail or call a program before the period opens.
    local operand=match
    if type(operand)=="table" and operand.op=="id" then operand=operand.inputs[1] end
    if period and type(operand)=="table" and operand.op~="ref" and operand.op~="arg"
        and operand.op~="actor" and operand.op~="local" then return end
    local fields={method,label(key),label(amount),label(period and period.first),label(period and period.last)}
    return {op="measure",name=event,member=table.concat(fields,"|"),inputs=key and {match} or {},
        boundaries=period and {period.first,period.last}}
end

function M.query(name,params,spec,value,pos)
    if spec.where or spec.since or spec.through then return end
    local amount
    if spec.reduce=="sum" then
        if type(value)~="table" or value.op~="event_arg" or value.inputs[1]~=pos or value.name~=spec.event then return end
        amount=value.member
    elseif spec.reduce~="count" or spec.value then return end
    local expr=M.expression(spec.event,spec.reduce,spec.by,spec.match,spec.during,amount)
    if expr then return {kind="query",name=name,params=params,result="int",body={a.finish(expr)}} end
end
return M
