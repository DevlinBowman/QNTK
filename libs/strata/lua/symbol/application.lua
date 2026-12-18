-- Project the same detached application identity for authoring, admission and history.
-- An edge is meaningful only inside its actual caller and for its linked target.
local M={}

function M.describe(owner,app,argument)
    return {owner=owner,site=app.site,definition=app.definition,parent=app.parent,
        role=app.role,argument=argument}
end

function M.at(node,site,argument)
    local app=node.applications and node.applications[site]
    if app then return M.describe(node.id,app,argument) end
end

function M.edge(node,index,target)
    local edge=node.uses[index]
    if edge and edge.id==target and edge.details then
        return M.at(node,edge.details.application,edge.site)
    end
end

-- Generated applications name their role. Linked calls must still name
-- the original caller-local ordinal and argument after transformation.
function M.index(node,use,target)
    if use.site then
        if use.index or use.argument then return end
        for i,edge in ipairs(node.uses) do
            local details=edge.details
            if edge.id==target and details and details.application==use.site and details.role==use.role then
                return i
            end
        end
    else
        local edge=node.uses[use.index]
        if edge and edge.id==target and edge.site==use.argument and edge.details and edge.details.application then
            return use.index
        end
    end
end

function M.direct(token)
    return token.op=="call" or token.op=="emit" or token.op=="publish"
        or token.op=="queue" or token.op=="enqueue"
end

-- Use the caller-local ordinal already validated and submitted to Strata.
function M.origin(records,token,ordinal)
    if not records or not records.Symbol then return end
    local ref=token.applicationSite
    if ref and not token.sourceUse then
        local node=records.Symbol[ref.owner]
        if node then return M.at(node,ref.site) end
    end
    if not ordinal or ordinal==0 or not token.sourceUse then return end
    local node=records.Symbol[token.sourceUse.owner]
    local target=records.SymbolProgram[token.name]
    if node and target then return M.edge(node,ordinal,target.id) end
end

return M
