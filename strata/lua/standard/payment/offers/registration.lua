-- One linked offer supplies the payment program, its inspection contract
-- and every referenced cost. Calls and decisions keep separate occurrences.
local S=require("lua.standard.symbols")
local M={}
local bindings=require("lua.standard.payment.costs.bindings")

local function remember(graph,costs)
    for _,item in ipairs(costs) do
        local rule=item.declaration
        assert(S.is(rule,"Cost"),"expected an offer cost")
        graph:declare(rule)
        graph.costs=graph.costs or {}
        graph.costs[rule.name]=rule
    end
end

function M.register(graph,token,owner,site)
    local offer,name=token.payment,token.name
    graph.offers=graph.offers or {}
    local entry=graph.offers[name]
    local methods=offer.methods or {{costs=offer.costs}}
    for _,method in ipairs(methods) do remember(graph,method.costs) end
    if not entry then
        local symbol=S.define("Payment",name,{prompt=offer.name,optional=offer.optional})
        local scope=graph:scope(symbol)
        local contract=scope.node.contract
        if offer.methods then
            contract.methods={}
            for i,method in ipairs(methods) do
                local costs=bindings.link(scope,method.costs,nil,nil,method.id)
                contract.methods[i]={id=method.id,costs=costs}
            end
        else
            contract.costs=bindings.link(scope,offer.costs)
        end
        entry={symbol=symbol,contract=contract}
        graph.offers[name]=entry
    end
    if owner then graph:use(owner,site,entry.symbol) end
    return entry.contract
end

function M.compile(graph,entities,option)
    local function allocate(row)
        row.id=#entities+1
        entities[row.id]=row
        return row.id
    end
    return require("lua.standard.payment.offers.compilation")(graph.offers or {},allocate,option,graph.costs)
end

return M
