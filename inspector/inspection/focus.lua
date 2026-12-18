-- Resolve temporary focus against this frame's mounted geometry. Keep
-- paths and entity IDs local, sharing only page-relative groups and labels.
local Layout = require("inspector.inspection.layout")
local Focus = {}

function Focus.pointer(screen,report)
    if not love.mouse or not love.mouse.getPosition then return end
    if love.window and love.window.hasMouseFocus and not love.window.hasMouseFocus() then return end
    local x,y = love.mouse.getPosition()
    local _,owner,box = screen:hit(x,y,"action")
    if not report then return nil,box end
    if owner then
        local path = owner:explain_bounds().path
        for _,node in ipairs(report.nodes) do
            if node.path==path then return node,box end
        end
    end
    local u,v = screen:localPoint(x,y)
    local nodes = screen.ui:inspect(u,v).nodes
    return nodes[#nodes],box
end

local function identity(link)
    if link then return link.object or link.entity or link.path or (link.region and link.region.path) end
end

function Focus.describe(node)
    if not node then return end
    local id = node.values.entity
    local name = Layout.name(node)
    return ((id and "Object #"..id.."  ·  " or "")..name):sub(1,120)
end

function Focus.publish(page,links,steps,node)
    local groups,targets = {},{}
    local function group(link)
        local key = identity(link)
        if not key then return end
        if not groups[key] then
            targets[#targets+1]=link
            groups[key]=#targets
        end
        return groups[key]
    end
    page.branches = {}
    for i,step in ipairs(steps) do page.branches[i]=group(step) end
    for i,row in ipairs(page.rows) do row.group=group(links[i]) end
    if node then
        page.hot = groups[node.values.entity] or groups[node.path]
        page.caption = Focus.describe(node)
    end
    return targets
end

function Focus.boxes(report,target,node)
    if node then return {node.bounds} end
    if not target then return end
    local key,boxes = identity(target),{}
    for _,item in ipairs(report.nodes) do
        if item.path==key or item.values.entity==key then boxes[#boxes+1]=item.bounds end
    end
    return boxes
end

return Focus
