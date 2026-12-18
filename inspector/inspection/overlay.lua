-- Draw over the submitted frame in the game's own logical coordinates.
-- Actual hit polygons and visible layout bounds are independent layers.
local function outline(g,box)
    if not box then return end
    if box.polygon then g.polygon("line",box.polygon)
    else g.rectangle("line",box.x,box.y,box.width,box.height) end
end

return function(screen,regions,nodes,selected,hover,boxes)
    local g = love.graphics
    local x,y,scale = screen:viewport()
    g.push("all")
    g.translate(x,y)
    g.scale(scale,scale)
    if nodes then
        g.setLineWidth(1/scale)
        g.setColor(1,.71,.25,.75)
        for _,node in ipairs(nodes) do outline(g,node.bounds) end
    end
    if regions then
        g.setLineWidth(2/scale)
        g.setColor(.49,.91,.78,.9)
        for _,r in ipairs(regions) do outline(g,r) end
    end
    g.setLineWidth(3/scale)
    g.setColor(.48,.75,1,1)
    outline(g,selected)
    for _,box in ipairs(boxes or {}) do
        g.setColor(.49,.91,.78,.23)
        g.rectangle("fill",box.x,box.y,box.width,box.height)
        g.setColor(.49,.91,.78,1)
        g.setLineWidth(2/scale)
        outline(g,box)
    end
    g.setColor(1,1,1,1)
    outline(g,hover)
    g.pop()
end
