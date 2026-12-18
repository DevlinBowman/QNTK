-- Share generated debit procedures and receipt schemas across commands.
-- An explicit library can coexist with additional inferred cost types.
local D=require("lua.standard.definition")
local S=require("lua.standard.symbols")
local receipts=require("lua.standard.payment.settlement.receipts")
local sequence=require("lua.sequence")
local M={}

function M.build(methods,extension)
    local operations,definitions,installed={},{},{}
    for _,method in ipairs(sequence(methods,"payment operations")) do
        if S.is(method,"Cost") then
            local op=method.operation
            if not installed[op] then
                installed[op]=true
                operations[#operations+1]=op
                if op.build then definitions[#definitions+1]=op:build() end
            end
        else
            operations[#operations+1]=method
        end
    end
    return D.compose(receipts.library(operations,extension),{definitions=definitions})
end

function M.install(book,graph)
    local costs=graph.costs
    local names,missing={},{}
    local existing=book.records.Payment
    for name in pairs(costs) do names[#names+1]=name end
    table.sort(names)
    for _,name in ipairs(names) do
        local cost=costs[name]
        if not existing or not existing[cost.operation.name] then missing[#missing+1]=cost end
    end
    local game=D.compose(book,M.build(missing,existing~=nil))
    if graph.offers and not book.records.PaymentMethod then
        -- Method identities belong to this assembly. Reusing a setup must
        -- never append them to the caller's original roster.
        game.entities={}
        for i,row in ipairs(book.entities or {}) do game.entities[i]=row end
        local offers=require("lua.standard.payment.offers.registration").compile(graph,game.entities)
        game=D.compose(game,offers)
    end
    return game
end

return M
