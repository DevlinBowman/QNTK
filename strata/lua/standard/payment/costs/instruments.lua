-- Turn a resource, selection or operation into a payment term. Each term
-- carries the affordability check and evidence for its adjusted amount.
local a=require("lua.author")
local Symbol=require("lua.symbol")
local products=require("lua.standard.payment.selection.products")
local resource=require("lua.standard.payment.costs.account")
local Instruments={}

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

function Instruments.Resource(spec)
    return resource.build(spec,priced)
end

function Instruments.Selection(spec)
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

function Instruments.Operation(spec)
    assert(spec.ready~=nil,"expected an operation requirement")
    return priced("operation",spec,spec.amount or 1,function(n)
        return a.either(a.eq(n,0),a.both(a.eq(n,1),spec.ready))
    end)
end

return Instruments
