-- Compile authorized compensation of an entire receipt. Check every instrument
-- first, then reserve the receipt and compensate newest-first in one transaction.
local a=require("lua.author")
local D=require("lua.standard.definition")
local receipts=require("lua.standard.payment.settlement.receipts")
local sequence=require("lua.sequence")
local receipt,completion=a.arg("receipt"),a.var("completion")
local valid,line=a.var("valid"),a.var("line")

local function header(key)
    return a.event_arg("Payment.committed",completion,key)
end

local function details(fact)
    local row={receipt=receipt,event=line}
    for _,key in ipairs({"supplier","subject","amount","debit"}) do
        row[key]=a.event_arg(fact,line,key)
    end
    return row
end

local function visit(ops,handlers,apply)
    local body={a.let("line",a.var("next")),a.assign("next",a.opening())}
    if not apply then body[#body+1]=a.assign("valid",false) end
    for _,op in ipairs(ops) do
        local handler,fact=handlers[op],receipts.fact(op)
        local row=details(fact)
        local steps={a.assign("next",a.event_arg(fact,line,"previous"))}
        if apply then
            local effects=sequence(handler.compensate(row),"payment compensation")
            assert(#effects>0,"missing compensation for "..op)
            for _,step in ipairs(sequence(effects,"program steps")) do steps[#steps+1]=step end
        else
            steps[#steps+1]=a.assign("valid",handler.eligible(row))
        end
        body[#body+1]=a.when(a.is_event(fact,line),steps)
    end
    return body
end

local function eligibility(name,spec,ops)
    local free=a.eq(a.history_by("Payment.reversing","receipt",receipt),a.opening())
    local complete=a.negate(a.eq(completion,a.opening()))
    local authority=spec.authorize(header("payer"),header("source"),receipt)
    return {kind="query",name=name..".allowed",params="receipt:event",result="bool",body={
        a.let("completion",a.invoke("Payment.completion",receipt)),
        a.let("valid",a.both(complete,free)),
        a.when(valid,{a.assign("valid",a.lt(0,header("count")))}),
        a.when(valid,{a.assign("valid",authority)}),
        a.when(valid,{
            a.let("next",header("last")),
            a.times(header("count"),{a.when(valid,visit(ops,spec.instruments,false))}),
        }),
        a.finish(valid),
    }}
end

return function(name,spec)
    local ops={}
    for op in pairs(spec.instruments) do ops[#ops+1]=op end
    assert(#ops>0,"missing compensation instruments")
    table.sort(ops)
    local apply=D.procedure(name..".apply","receipt:event",{
        a.guard(a.invoke(name..".allowed",receipt),"payment cannot be reversed"),
        a.let("completion",a.invoke("Payment.completion",receipt)),
        a.let("next",header("last")),
        a.emit("Payment.reversing",receipt,a.id(a.actor())),
        a.times(header("count"),visit(ops,spec.instruments,true)),
        a.emit("Payment.reversed",receipt,a.id(a.actor())),
    })
    local reverse=D.procedure(name,"receipt:event",{
        a.guard(a.attempt(apply.name,receipt),"compensation denied"),
    })
    return {definitions={eligibility(name,spec,ops),apply,reverse}}
end
