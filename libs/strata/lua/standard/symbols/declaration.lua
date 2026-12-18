-- Reserve identities while following recursive contracts. Roll back every
-- incoming edge and new identity if a nested contract fails to link.
local transaction=require("lua.standard.symbols.transaction")
local function reserve(graph,symbol)
    local id=symbol.id
    if graph.expanding then transaction.declare(graph.expanding,graph,id) end
    local node={id=id,name=symbol.name,kind=symbol.kind,uses={}}
    graph.nodes[id],graph.ids[id],graph.users[id]=node,symbol,{}
    table.insert(graph.declaring,symbol)
    local fields=graph.api.fields(symbol)
    if symbol.kind=="Selector" then require("lua.standard.selection.constraints").describe(fields) end
    node.contract=graph:lower(symbol,fields,"")
    return node.contract
end

local function finish(graph,success)
    if not success then
        for users,count in pairs(graph.declaring.lengths) do
            for i=#users,count+1,-1 do users[i]=nil end
        end
    end
    for _,symbol in ipairs(graph.declaring) do
        local id=symbol.id
        if success then
            if symbol.kind=="Selector" and not graph.restrictedSelectors then graph.selectors[symbol.name]=symbol end
        else
            graph.nodes[id],graph.ids[id],graph.users[id]=nil,nil,nil
        end
    end
    graph.declaring=nil
end

return function(graph,symbol)
    assert(graph.api.is(symbol),"expected a definition")
    local id=symbol.id
    if graph.ids[id] then
        assert(graph.ids[id]==symbol,"duplicate definition "..id)
        return graph.nodes[id].contract
    end
    if graph.declaring then return reserve(graph,symbol) end
    graph.declaring={lengths={}}
    local success,contract=pcall(reserve,graph,symbol)
    finish(graph,success)
    if not success then error(contract,0) end
    return contract
end
