-- Keep each unpaid commitment addressable by its opening event. Release its
-- hold and close the entry before invoking payment or compensation listeners.
local a=require("lua.author")
local D=require("lua.standard.definition")
local terms=require("lua.standard.obligation.terms")
local M={}
local receipt,entry=a.arg("receipt"),a.var("entry")

local function ledger(name,spec)
    local holds=spec.allocation and assert(spec.allocation.holds,"expected an allocation")
    assert(not holds or not (spec.debit or spec.compensate),"allocation owns debit and compensation")
    local function find(key) return a.lookup(name..".receipt",key) end
    return {
        holds=holds,find=find,
        debit=holds and holds.debit or assert(spec.debit),
        compensate=holds and holds.compensate or assert(spec.compensate),
        load=function() return a.let("entry",a.nth(find(receipt),1)) end,
        get=function(field) return a.get(entry,name.."."..field) end,
        set=function(field,value) return a.set(entry,name.."."..field,value) end,
        reserve=function(who,n)
            if not holds then return a.when(false,{}) end
            return a.when(a.lt(0,n),{holds.reserve(who,n)})
        end,
        release=function(id,n)
            if not holds then return a.when(false,{}) end
            return a.when(a.both(a.exists(id),a.lt(0,n)),{holds.release(a.recover(id),n)})
        end,
    }
end

local function capture(name,book)
    local payer,amount,paid=a.arg("payer"),a.arg("amount"),a.arg("paid")
    local debit,reference=book.debit(payer,paid,a.anchor())
    if reference then debit[#debit+1]=book.set("debit",reference) end
    return D.procedure(name..".open","payer:ref amount:int paid:int",{
        a.guard(a.invoke(name..".open.allowed",payer,amount,paid),"invalid debit"),
        a.mandatory({
            a.let("entry",a.create()),
            book.set("payer",a.id(payer)),book.set("obligor",a.id(payer)),
            book.set("paid",paid),book.set("balance",a.sub(amount,paid)),
            book.reserve(payer,book.get("balance")),
            a.when(a.lt(0,paid),debit),
            book.set("receipt",a.anchor()),
            a.emit(name..".opened",a.anchor(),a.id(payer),amount,paid,book.get("debit")),
        }),
    },"event",a.anchor())
end

local function settle(name,book)
    local body={a.guard(a.invoke(name..".active",receipt),"inactive obligation"),book.load()}
    for _,key in ipairs({"payer","obligor","paid","balance","debit"}) do
        body[#body+1]=a.let(key,book.get(key))
    end
    local who,payer=a.var("obligor"),a.var("payer")
    local due,paid=a.var("balance"),a.var("paid")
    local valid=a.var("valid")
    local debit,reference=book.debit(a.recover(who),due,receipt)
    if reference then debit[#debit+1]=a.assign("final",reference) end
    body[#body+1]=a.let("valid",a.invoke(name..".payable",receipt))
    body[#body+1]=a.mandatory({
        book.release(who,due),a.retire(entry),
        a.when(valid,{
            a.let("final",a.opening()),a.when(a.lt(0,due),debit),
            a.emit(name..".settled",receipt,who,due,a.var("final")),
        }),
        a.when(a.negate(valid),{
            a.when(a.lt(0,paid),book.compensate(payer,paid,receipt,a.var("debit"))),
            a.emit(name..".released",receipt,payer,paid,a.var("debit")),
        }),
    })
    return D.procedure(name..".settle","receipt:event",body,"bool",valid)
end

function M.declare(name,spec)
    local book=ledger(name,spec)
    local fields={{name..".receipt","event",0},{name..".debit","event",0},{name..".paid","int",0},{name..".balance","int",0}}
    for _,key in ipairs({"payer","obligor"}) do
        fields[#fields+1]={name.."."..key,"id",assert(spec.default)}
    end
    return D.compose({fields=fields,definitions={
        D.fact(name..".opened","receipt:event payer:id amount:int paid:int debit:event"),
        D.fact(name..".settled","receipt:event obligor:id amount:int debit:event"),
        D.fact(name..".released","receipt:event payer:id paid:int debit:event"),
        capture(name,book),settle(name,book),
    }},terms(name,book,spec),require("lua.standard.obligation.evidence").library(name))
end
return M
