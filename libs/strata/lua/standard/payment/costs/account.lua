-- Resolve a declared account once for named costs and inline terms. Keep
-- allocation holds, quantity floors and allowance limits with their owners.
local a=require("lua.author")
local S=require("lua.symbol")
local reservations=require("lua.standard.payment.selection.reservations")
local M={}

local function terms(spec)
    assert(not (spec.operation or spec.balance or spec.account or spec.pool or spec.debit or
        spec.returnsDebit~=nil or spec.boundary),"account supplies its own operation and balance")
    local copy={}
    for key,value in pairs(spec) do copy[key]=value end
    return copy
end

function M.named(spec)
    if not spec.resource then return S.snapshot(spec) end
    assert(not spec.allocation,"choose a resource or an allocation")
    local account=spec.resource
    local result=terms(spec)
    result.balance=assert(account.available,"missing resource balance")
    result.operation=assert(account.operation,"missing resource operation")
    result.boundary=account.boundary
    return result
end

local function resolve(spec)
    if spec.resource then
        local term=M.named(spec)
        local subject=assert(term.subject,"missing supplier")
        term.balance=term.balance(subject)
        return term
    end
    if not spec.allocation then return spec end
    local ledger=assert(spec.allocation.holds,"expected an allocation")
    local term=terms(spec)
    term.operation,term.returnsDebit=ledger.operation,true
    term.balance=ledger.available(assert(term.subject,"missing supplier"))
    return term
end

function M.build(request,priced)
    local spec=resolve(request)
    local n=assert(spec.amount,"missing payment amount")
    local minimum=spec.minimum or 1
    assert(type(minimum)=="number" and minimum>=0 and minimum%1==0,"invalid payment minimum")
    local balance=assert(spec.balance,"missing balance")
    local term=priced("resource",spec,n,function(value) return a.between(value,minimum,balance) end)
    term.claim=reservations.claim(spec,term)
    term.boundary=spec.boundary
    return term
end
return M
