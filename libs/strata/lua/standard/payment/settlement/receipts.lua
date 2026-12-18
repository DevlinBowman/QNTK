-- Link typed debits to their payment in reverse expenditure order. The receipt
-- uses stable identities so neither inspection nor reversal requires a live source.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local R={}
local receipt,last,count=a.var("payment.receipt"),a.var("payment.last"),a.var("payment.count")
local payer,source=a.var("payment.payer"),a.var("payment.source")

local Symbols=require("lua.standard.symbols")

function R.events(operation)
    if Symbols.is(operation,"Cost") then operation=operation.operation end
    local op=Symbols.name(operation,"Operation")
    local name="Payment."..op
    return {operation=op,fact=name..".paid",adjustment=name..".adjusted"}
end

function R.fact(op) return R.events(op).fact end

local function latest(key)
    local params=key..":id ordinal:int"
    local event=a.history_by("Payment.committed",key,a.arg(key),a.arg("ordinal"))
    return D.guarded_query("Payment.by."..key,params,"event",a.negate(a.eq(event,a.opening())),
        a.event_arg("Payment.committed",event,"receipt"),a.opening())
end

local function shared()
    local id=a.arg("receipt")
    local defs={
        require("lua.standard.payment.selection.products").definition(),
        D.fact("Payment.decision","work:event step:event payer:id source:id receipt:event paid:bool optional:bool"),
        D.query("Payment.decisionByWork","work:event ordinal:int","event",
            a.history_by("Payment.decision","work",a.arg("work"),a.arg("ordinal"))),
        D.query("Payment.decisionByStep","step:event","event",
            a.history_by("Payment.decision","step",a.arg("step"))),
        D.fact("Payment.change","adjustment:event layer:int binding:id before:int after:int"),
        D.query("Payment.changeCount","adjustment:event","int",
            a.count_by("Payment.change","adjustment",a.arg("adjustment"))),
        D.query("Payment.changeAt","adjustment:event ordinal:int","event",
            a.history_by("Payment.change","adjustment",a.arg("adjustment"),a.arg("ordinal"))),
        D.fact("Payment.opened","payer:id source:id cause:event"),
        D.fact("Payment.method","receipt:event method:id"),
        D.query("Payment.methodFor","receipt:event","event",a.history_by("Payment.method","receipt",id)),
        D.fact("Payment.committed","receipt:event payer:id source:id last:event count:int adjustment:event"),
        D.fact("Payment.reversing","receipt:event actor:id"),
        D.fact("Payment.reversed","receipt:event actor:id"),
        D.query("Payment.completion","receipt:event","event",a.history_by("Payment.committed","receipt",id)),
        D.query("Payment.reversal","receipt:event","event",a.history_by("Payment.reversed","receipt",id)),
        latest("payer"),latest("source"),
    }
    return defs
end

function R.library(operations,extension)
    local defs=extension and {} or shared()
    local records,evidence={},{}
    for _,operation in ipairs(sequence(operations,"payment operations")) do
        local events=R.events(operation)
        local op=events.operation
        assert(not records[op],"duplicate payment operation")
        records[op]=events
        local function fact(name,kind,signature)
            local symbol=Symbols.is(operation) and operation.id or nil
            evidence[name]={kind=kind,operation=op,symbol=symbol}
            local event=Symbols.define("Fact",name,{operation=operation})
            defs[#defs+1]=D.fact(event,signature)
        end
        fact(events.adjustment,"adjustment","receipt:event supplier:id base:int amount:int previous:event contributors:list uses:list")
        fact(events.fact,"debit","receipt:event supplier:id subject:id amount:int previous:event debit:event")
    end
    return {definitions=defs,records={Payment=records,PaymentEvidence=evidence}}
end

local adjusted=a.var("payment.adjusted")
-- Only read the exact frozen contributor query's children. A nested
-- purchase can use the same modifier before this receipt is published.
local function changes(name,quote)
    local function field(key) return a.event_arg(name,a.var("payment.change"),key) end
    return a.results(name,"payment.change",quote,quote,{
        a.emit("Payment.change",adjusted,field("layer"),field("binding"),field("before"),field("after")),
    })
end

local function mark(event,term,role)
    local app=term.application
    if app then require("lua.standard.symbols.fields").generated(event,app,role) end
end

function R.adjustment(term,supplier,base,amount,contributors,uses,name,quote)
    local event=a.publish(R.events(term.operation).adjustment,receipt,a.id(supplier),base,amount,adjusted,contributors,uses)
    mark(event,term,"adjustment")
    local changed=a.either(a.negate(a.eq(base,amount)),a.lt(0,a.count(contributors)))
    local steps={a.assign("payment.adjusted",event)}
    if name then steps[#steps+1]=changes(name,quote) end
    return a.when(a.either(changed,a.lt(0,a.count(uses))),steps)
end

function R.debit(term,supplier,item,n,invoke)
    local steps={a.let("supplierId",a.id(supplier)),a.let("subjectId",a.id(item))}
    mark(invoke,term,"operation")
    local reference=a.opening()
    if term.returnsDebit then
        steps[#steps+1]=a.let("debit",invoke)
        reference=a.var("debit")
        steps[#steps+1]=a.guard(a.negate(a.eq(reference,a.opening())),"missing debit evidence")
    else
        steps[#steps+1]=invoke
    end
    local line=a.publish(R.fact(term.operation),receipt,a.var("supplierId"),a.var("subjectId"),n,last,reference)
    mark(line,term,"debit")
    steps[#steps+1]=a.assign("payment.last",line)
    steps[#steps+1]=a.assign("payment.count",a.add(count,1))
    if term.application then
        local group=a.undertake(steps)
        mark(group,term)
        return {group}
    end
    return steps
end

-- All choices have been made. Keep consumption and all debits inside one
-- input, then allow reactions to the completed bill to ask for more input.
function R.commit(steps,spec,spend,debits)
    local who,origin=assert(spec.payer),assert(spec.source)
    steps[#steps+1]=a.let("payment.payer",a.id(who))
    steps[#steps+1]=a.let("payment.source",a.id(origin))
    steps[#steps+1]=a.let("payment.adjusted",a.opening())
    steps[#steps+1]=a.let("payment.last",a.opening())
    steps[#steps+1]=a.let("payment.count",0)
    steps[#steps+1]=a.let("payment.receipt",a.opening())
    spend[#spend+1]=a.assign("payment.receipt",a.publish("Payment.opened",payer,source,a.var("payment.cause")))
    if spec.method then spend[#spend+1]=a.emit("Payment.method",receipt,a.id(spec.method)) end
    for _,step in ipairs(debits) do spend[#spend+1]=step end
    steps[#steps+1]=a.atomic(spend)
    steps[#steps+1]=a.emit("Payment.committed",receipt,payer,source,last,count,adjusted)
    return receipt
end

local function details(s,actor,adjustment)
    local rows={}
    for i=s:query(actor,"Payment.changeCount",{adjustment}),1,-1 do
        local event=s:query(actor,"Payment.changeAt",{adjustment,i})
        local item=s:inputsAt(event,"Payment.change")
        assert(item.adjustment==adjustment,"broken modifier evidence")
        rows[#rows+1]={event=event,layer=item.layer,binding=item.binding,before=item.before,after=item.after}
    end
    return rows
end

local function link(s,id,event,kind)
    local inputs,name=s:inputsAt(event)
    local evidence=s:record("PaymentEvidence",name)
    assert(inputs.receipt==id and evidence.kind==kind,"broken payment link")
    return inputs,evidence
end

local function adjustments(s,actor,id,current)
    local entries={}
    while current~=0 do
        local inputs,evidence=link(s,id,current,"adjustment")
        entries[#entries+1]={operation=evidence.operation,symbol=evidence.symbol,event=current,
            application=s:occurrence(current).application,
            supplier=inputs.supplier,base=inputs.base,amount=inputs.amount,
            contributors=s:items(inputs.contributors),uses=s:items(inputs.uses),changes=details(s,actor,current)}
        current=inputs.previous
    end
    for i=1,math.floor(#entries/2) do
        local j=#entries-i+1
        entries[i],entries[j]=entries[j],entries[i]
    end
    return entries
end

-- Trusted host view. Project only the evidence authorized for a given player.
function R.inspect(s,actor,id)
    local completion=s:query(actor,"Payment.completion",{id})
    if completion==0 then return nil end
    local header=s:inputsAt(completion,"Payment.committed")
    local cause=s:inputsAt(id,"Payment.opened").cause
    local current,lines=header.last,{}
    for i=header.count,1,-1 do
        local inputs,evidence=link(s,id,current,"debit")
        lines[i]={operation=evidence.operation,symbol=evidence.symbol,event=current,
            application=s:occurrence(current).application,supplier=inputs.supplier,
            subject=inputs.subject,amount=inputs.amount,debit=inputs.debit}
        current=inputs.previous
    end
    assert(current==0,"incomplete payment")
    local method=s:query(actor,"Payment.methodFor",{id})
    local selected=method~=0 and s:inputsAt(method,"Payment.method").method or nil
    return {receipt=id,method=selected,payer=header.payer,source=header.source,cause=cause,lines=lines,
        committed=completion,adjustments=adjustments(s,actor,id,header.adjustment),reversed=s:query(actor,"Payment.reversal",{id})}
end
return R
