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

return M
