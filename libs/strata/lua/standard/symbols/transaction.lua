-- Keep an ordered expansion atomic. Journal only touched edges, newly
-- declared identities and mutable setup indexes, leaving other scopes live.
local M={}

local function remember(tx,object,key)
    local original=object[key]
    tx[#tx+1]=function() object[key]=original end
end

local function saveMap(tx,object,key)
    local map=object[key]
    if not map then return remember(tx,object,key) end
    local before={}
    for k,v in pairs(map) do before[k]=v end
    tx[#tx+1]=function()
        for k in pairs(map) do map[k]=nil end
        for k,v in pairs(before) do map[k]=v end
    end
end

function M.append(tx,rows)
    if tx.lengths[rows] then return end
    local count=#rows
    tx.lengths[rows]=count
    tx[#tx+1]=function()
        for i=#rows,count+1,-1 do rows[i]=nil end
    end
end

function M.declare(tx,graph,id)
    tx[#tx+1]=function()
        graph.nodes[id],graph.ids[id],graph.users[id]=nil,nil,nil
    end
end

local function checkpoint(tx,scope)
    local graph=scope.graph
    for _,key in ipairs({"queries","selections","selectors","offers","costs","expansions"}) do
        saveMap(tx,graph,key)
    end
    if graph.expansions then saveMap(tx,graph.expansions,scope.owner) end
    saveMap(tx,graph.indexed,scope.owner)
    saveMap(tx,scope.node,"applications")
    saveMap(tx,scope,"expressions")
    remember(tx,scope,"checkedInputs")
    for _,binding in pairs(scope.node.bindings) do M.append(tx,binding.reads) end
end

local function run(graph,scope,expand,...)
    local parent=graph.expanding
    local tx={lengths={}}
    if scope then checkpoint(tx,scope) end
    graph.expanding=tx
    local ok,result=pcall(expand,scope or graph,...)
    graph.expanding=parent
    if not ok then
        for i=#tx,1,-1 do tx[i]() end
        error(result,0)
    end
    if parent then
        for _,undo in ipairs(tx) do parent[#parent+1]=undo end
    end
    return result
end

function M.run(scope,expand,...)
    return run(scope.graph,scope,expand,...)
end

-- Creating the first scope also registers an owner. Undo that registration
-- and any nested expansion when the enclosing command fails to assemble.
function M.scoped(graph,owner,expand,...)
    local function assemble(g,...)
        local node=g.nodes[owner.id]
        if node then remember(g.expanding,node,"bindings") end
        return M.run(g:scope(owner),expand,...)
    end
    return run(graph,nil,assemble,...)
end

return M
