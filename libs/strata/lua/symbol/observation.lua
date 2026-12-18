-- A rule observes one program at a particular phase. Use the same reference
-- for graph construction and admission, including books with no catalog.
local Symbol=require("lua.symbol")
local generatedOwner=require("lua.symbol.program")
local M={}

function M.resolve(owners,rule)
    local observed=rule.observes
    if observed~=nil then
        assert(Symbol.is(observed) and observed.name==rule.on,
            "inconsistent rule target for "..rule.name)
    end
    return Symbol.resolve(owners,observed or rule.on)
end

local function describes(node,rule,observed)
    local contract=node and node.contract
    if not contract or contract.phase~=rule.phase or contract.on~=rule.on then return false end
    if not Symbol.is(observed) then return true end
    for _,edge in ipairs(node.uses) do
        if edge.site==rule.phase and edge.id==observed.id then return true end
    end
    return false
end

function M.check(owners,records,rule)
    local observed=M.resolve(owners,rule)
    local coverage=records and records.SymbolCatalog and records.SymbolCatalog.coverage
    if not coverage then return end
    local node=records.Symbol[generatedOwner{kind="rule",name=rule.name}]
    if node or (coverage.complete and Symbol.is(observed)) then
        assert(describes(node,rule,observed),"invalid rule observation for "..rule.name)
    end
end

return M
