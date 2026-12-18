-- Compile a payment into ordered affordability checks and a matching expenditure.
-- Freeze identities and quantities before debiting. Receipt facts survive retirement.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Symbol=require("lua.symbol")
local sequence=require("lua.sequence")
local receipts=require("lua.standard.payment.settlement.receipts")
local P={inspect=receipts.inspect,reversal=require("lua.standard.payment.settlement.reversal")}
P.Obligation=require("lua.standard.obligation.commitment").declare
P.inspectObligation=require("lua.standard.obligation.evidence").inspect

local function instrument(kind,spec,condition)
    assert(spec.returnsDebit==nil or type(spec.returnsDebit)=="boolean","invalid debit contract")
    assert(kind=="selection" or spec.selected==nil,"selection requires a selection instrument")
    local op=assert(spec.operation,"missing payment operation")
    local key=spec.key or Symbol.name(op,"Operation")
    return {
        application=spec.application,kind=kind,operation=op,returnsDebit=spec.returnsDebit,supplier=assert(spec.subject,"missing supplier"),
        check={key,condition,reason=spec.reason or "cannot pay "..key,parameter=spec.parameter},
        selected=spec.selected,candidates=spec.candidates,
    }
end

local reservations=require("lua.standard.payment.selection.reservations")
local products=require("lua.standard.payment.selection.products")
P.link=require("lua.standard.payment.costs.bindings").link
P.product,P.present=products.requireProduct,products.present
P.products=products.inspect

local resource=require("lua.standard.payment.costs.account")

-- All instruments use the same adjusted quantity and evidence contract.
local function priced(kind,spec,base,allowed)
    local amount,contributors,claims=base
    if spec.adjust then
        amount,contributors,claims=spec.adjust(base)
        assert(amount,"missing adjusted amount")
    end
    local valid=allowed(amount)
    if spec.adjust then valid=a.both(a.negate(a.lt(base,0)),valid) end
    local term=instrument(kind,spec,valid)
    term.amount=amount
    if spec.adjust then term.base,term.contributors,term.uses=base,contributors,claims end
    return term
end

function P.Resource(spec)
    return resource.build(spec,priced)
end

function P.Selection(spec)
    local pool=assert(spec.candidates,"missing payment candidates")
    if spec.bind then return products.selection(spec,priced) end
    local function allows(n)
        local valid=a.selection_options(a.empty(),{{items=pool,count=n}},true)
        if not spec.selected then return valid end
        local chosen=a.both(a.lt(0,n),a.contains(pool,spec.selected))
        if spec.waived then chosen=a.either(chosen,a.both(a.eq(n,0),spec.waived)) end
        return a.both(valid,chosen)
    end
    return priced("selection",spec,spec.amount or 1,allows)
end

function P.Operation(spec)
    assert(spec.ready~=nil,"expected an operation requirement")
    return priced("operation",spec,spec.amount or 1,function(n)
        return a.either(a.eq(n,0),a.both(a.eq(n,1),spec.ready))
    end)
end

-- Never evaluate an inactive addition's contributor or use queries. Keep
-- the quote cursor immediately after the direct contributor query.
local function freezeEvidence(steps,key,term)
    local guarded=term.active~=nil
    local read=guarded and {} or steps
    local function capture(suffix,value,empty)
        local name=key..suffix
        if guarded then steps[#steps+1]=a.let(name,empty) end
        read[#read+1]=guarded and a.assign(name,value) or a.let(name,value)
    end
    if term.contributors then
        capture(".contributors",term.contributors,a.empty())
        if term.contributors.change then capture(".quote",a.cursor(),a.opening()) end
    end
    if term.uses then capture(".uses",term.uses,a.empty()) end
    if guarded and #read>0 then steps[#steps+1]=a.when(term.active,read) end
end

local function freeze(steps,key,term)
    steps[#steps+1]=a.let(key..".supplier",term.supplier)
    if term.boundary then
        steps[#steps+1]=a.let(key..".period",term.boundary(a.var(key..".supplier")))
    end
    steps[#steps+1]=a.let(key..".amount",term.amount)
    if term.base then steps[#steps+1]=a.let(key..".base",term.base) end
    freezeEvidence(steps,key,term)
    if term.kind=="selection" then
        local first=products.first(term,a.var(key..".amount"))
        steps[#steps+1]=a.let(key..".selected",first)
    end
end

-- A modifier can affect several terms of the same payment. Reserve each
-- identity once, after decisions and before an opening listener can reuse it.
local W=require("lua.standard.watch")
local function consume(steps,uses)
    if not uses then return end
    local item=a.var("payment.modifier")
    steps[#steps+1]=a.each(uses,"payment.modifier",W.consume(item))
end

local function needed(key,term)
    local result=a.lt(0,a.var(key..".amount"))
    for _,field in ipairs({"contributors","uses"}) do
        if term[field] then result=a.either(result,a.lt(0,a.count(a.var(key.."."..field)))) end
    end
    return result
end

local function debit(key,term)
    local supplier,n=a.var(key..".supplier"),a.var(key..".amount")
    local op=term.operation
    if term.kind=="selection" then
        local item=a.var("payment.item")
        local line=receipts.debit(term,supplier,item,1,a.invoke(op,supplier,item))
        return a.each(a.var(key..".selected"),"payment.item",line)
    end
    local invoke=a.invoke(op,supplier)
    if term.kind=="resource" then invoke=a.invoke(op,supplier,n) end
    local steps=receipts.debit(term,supplier,supplier,n,invoke)
    if term.boundary then
        local current=a.eq(a.var(key..".period"),term.boundary(supplier))
        table.insert(steps,1,a.guard(current,"allowance expired"))
    end
    return a.when(a.lt(0,n),steps)
end

-- The declaration can retain the exact receipt across later prompts. Build
-- a private copy of the commit tail so ordinary uses of the plan stay unchanged.
local function plan(checks,steps,commit,receipt,required)
    local function build(key)
        local body,tail={unpack(steps)},{unpack(commit)}
        if key then tail[#tail+1]=a.assign(key,receipt) end
        body[#body+1]=a.when(required,{a.mandatory(tail)})
        return {a.when(true,body)}
    end
    return {requires=checks,apply=build(),capture=build}
end

-- The result fits Rulebook.action directly. A rulebook which splits admission
-- from commitment must run all requirements before invoking the trusted steps.
function P.All(spec)
    local checks,steps,debits,seen={},{},{},{}
    for _,check in ipairs(sequence(spec.authority or {},"payment authority")) do checks[#checks+1]=check end
    local choices=reservations.new()
    local uses
    local required=false
    for index,term in ipairs(sequence(spec.terms,"payment terms")) do
        local name=Symbol.name(term.operation,"Operation")
        if seen[name] then
            assert(term.kind==seen[name] and term.kind~="operation","incompatible payment operation "..name)
        end
        seen[name]=term.kind
        local key="payment."..index
        choices:add(index,term,checks)
        freeze(steps,key,term)
        if spec.skipEmpty then required=a.either(required,needed(key,term)) end
        local claimed=term.uses and a.var(key..".uses") or a.empty()
        if term.uses then uses=uses and a.union(uses,claimed) or claimed end
        if term.base then
            debits[#debits+1]=receipts.adjustment(term,a.var(key..".supplier"),
                a.var(key..".base"),a.var(key..".amount"),
                term.contributors and a.var(key..".contributors") or a.empty(),claimed,
                term.contributors and term.contributors.change,a.var(key..".quote"))
        end
        debits[#debits+1]=debit(key,term)
    end
    assert(#debits>0,"empty payment")
    choices:prepare(spec.payer,checks,steps)
    local commit,spend={},{}
    consume(spend,uses)
    local receipt=receipts.commit(commit,spec,spend,debits)
    if spec.committed then
        for _,step in ipairs(sequence(spec.committed(receipt),"payment completion")) do commit[#commit+1]=step end
    end
    local result=plan(checks,steps,commit,receipt,not spec.skipEmpty or required)
    result.periods=require("lua.standard.payment.consent.periods").terms(spec.terms)
    result.payer,result.source=spec.payer,spec.source
    products.stage(result,choices)
    return result
end
local alternatives=require("lua.standard.payment.consent.alternatives")
function P.Any(name,spec)
    return alternatives(name,spec,P.All)
end
local resolution=require("lua.standard.payment.consent.resolution")
P.Resolution=resolution.declare
P.inspectResolution=resolution.inspect
P.inspectStep=resolution.inspectStep
P.library=require("lua.standard.payment.library").build
P.events=receipts.events

function P.pricing(name,spec)
    return require("lua.standard.payment.pricing.bill")(P,name,spec)
end

function P.Cost(label,spec)
    return require("lua.standard.payment.costs.declaration").define(P,label,spec)
end
P.offers=require("lua.standard.payment.offers.declaration")
return require("lua.authoring.arguments").exports("S.Payment.",P)
