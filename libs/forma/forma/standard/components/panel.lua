-- Draw a panel around its child and publish the optional hit region.
-- Placement supplies box geometry, while the component owns paint and input.
return function(F)
    return F.layout {
        properties = { top_left=-1,top_right=-1,bottom_left=-1,bottom_right=-1, key = "", color = F.color, radius = F.number { default = 0, min = 0 } },
        measure = function(m)
            local w, h = m:measure(1)
            return m.width or w, m.height or h
        end,
        arrange = function(a)
            local w, h = a:size(1)
            a:place(1, (a.width - w) / 2, (a.height - h) / 2)
        end,
        draw = function(c, region)
            local ink = c.color
            if ink then
                love.graphics.setColor(ink[1], ink[2], ink[3], ink[4])
                if math.max(c.top_left,c.top_right,c.bottom_left,c.bottom_right)>=0 then
                    require("forma.standard.components.corners")(love.graphics,c)
                else
                    love.graphics.rectangle("fill", 0, 0, c.width, c.height, c.radius, c.radius)
                end
            end
            if c.key ~= "" then region(c.key, 0, 0, c.width, c.height) end
        end,
    }
end
