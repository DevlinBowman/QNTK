-- Navigate Forma's published hierarchy by its own parent links. Resolve
-- action targets separately because many painted nodes accept no input.
local Rows = require("developer.inspection.rows")
local Motions = require("developer.inspection.motions")
local Layout = {}

function Layout.name(node)
    local values = node.values
    if values.label and values.label~="" then return values.label end
    if values.id and values.id~="" then return values.id end
    return node.parent and node.path:sub(#node.parent+2) or node.path
end

local function bounds(b)
    if not b then return "clipped" end
    return ("%.5g, %.5g  ·  %.5g × %.5g"):format(b.x,b.y,b.width,b.height)
end

function Layout.node(nodes,path)
    for _,node in ipairs(nodes) do if node.path==path then return node end end
    return nodes[1]
end

local function attachment(rows,node,regions)
    for _,region in ipairs(regions) do
        if region.path==node.path then
            Motions.attachments(rows,region)
            return
        end
    end
end

function Layout.inspect(report,regions,path,offset,hover)
    local node = Layout.node(report.nodes,path)
    local rows = Rows.new("UI / "..Layout.name(node).." · "..node.kind,offset)
    attachment(rows,node,regions)
    rows:add("Visible bounds",bounds(node.bounds))
    rows:add("Focused",tostring(node.focused))
    rows:add("Measure / arrange",node.measures.." / "..node.arrangements)
    for _,key in ipairs(Rows.keys(node.values)) do
        local value = node.values[key]
        local object = key=="entity" and type(value)=="number" and value>0 and value
        rows:add(key,Rows.scalar(value),object and {object=object} or nil)
    end
    local target
    for _,child in ipairs(report.nodes) do
        if child.parent==node.path then
            if hover and child.path==hover.path then target=rows.count+1 end
            rows:add(Layout.name(child),child.kind,{path=child.path,entity=child.values.entity})
        end
    end
    if target then
        local start = Rows.reveal(offset,target,rows.count)
        if start~=offset then return Layout.inspect(report,regions,path,start) end
    end
    return rows,node
end

return Layout
