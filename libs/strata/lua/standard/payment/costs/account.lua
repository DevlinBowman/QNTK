-- Resolve a declared account once for named costs and inline terms. Keep
-- allocation holds, quantity floors and allowance limits with their owners.
local a=require("lua.author")
local S=require("lua.symbol")
local reads=require("lua.authoring.reads")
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
    if spec.resource then return M.named(spec) end
    if not spec.allocation then return spec end
    local ledger=assert(spec.allocation.holds,"expected an allocation")
    local term=terms(spec)
    term.operation,term.returnsDebit=ledger.operation,true
    term.balance=ledger.available
    return term
end

-- Storage identity belongs to the declaration. Two availability queries
-- may quote different limits against the same underlying quantity.
local function identity(kind,source)
    if kind=="Query" and source.balanceField then
        kind,source="Field",source.balanceField
    end
    return kind.."."..S.name(source,kind)
end

function M.isSource(source)
    return S.is(source,"Field") and source.type=="int"
        or reads.subjectQuery(source) and source.returns=="int"
end

local function poolKey(pool)
    if M.isSource(pool) then return identity(pool.kind,pool) end
    assert(type(pool)=="string" and #pool>0,"invalid resource pool")
    return "named."..pool
end

local function reference(balance)
    if not S.is(balance) then return reads.address(balance) end
    assert(M.isSource(balance),"expected a balance field or query")
    return balance.kind,balance
end

local function pool(spec,kind,owner)
    if spec.pool~=nil then return poolKey(spec.pool) end
    if kind then return identity(kind,owner) end
    return identity("Operation",assert(spec.operation,"missing payment operation"))
end

local function bind(spec)
    local limit=assert(spec.balance,"missing balance")
    local kind,owner,subject=reference(limit)
    local account=spec.account or subject or assert(spec.subject,"missing supplier")
    if S.is(limit) then
        limit=kind=="Field" and a.get(account,owner) or owner(account)
    end
    return {pool=pool(spec,kind,owner),account=account,limit=limit}
end

function M.build(request,priced)
    local spec=resolve(request)
    local n=assert(spec.amount,"missing payment amount")
    local minimum=spec.minimum or 1
    assert(type(minimum)=="number" and minimum>=0 and minimum%1==0,"invalid payment minimum")
    local balance=bind(spec)
    local term=priced("resource",spec,n,function(value) return a.between(value,minimum,balance.limit) end)
    term.balance=balance
    term.boundary=spec.boundary
    return term
end
return M
