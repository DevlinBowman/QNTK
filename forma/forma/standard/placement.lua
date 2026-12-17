-- Place intrinsic children in authored rectangles, preserving declaration order.
-- Snapshot slots at build time so a later edit cannot change a mounted layout.
local function install_plane(F)
    function F.plane(rect)
        local children, slots = {}, {}
        local plane = {}
        local width, height = rect.w, rect.h
        function plane:add(slot, declaration, center)
            children[#children + 1] = declaration
            slots[#slots + 1] = { x = slot.x, y = slot.y, w = slot.w, h = slot.h, center = center }
        end
        function plane:build()
            local Layout = F.layout {
                width = width, height = height,
                measure = function(m)
                    for i = 1, m.count do
                        local box = slots[i]
                        m:measure(i, box.w, box.h)
                    end
                    return width, height
                end,
                arrange = function(a)
                    for i = 1, a.count do
                        local box = slots[i]
                        local _, h = a:size(i)
                        local dy = box.center and math.max(0, (box.h - h) / 2) or 0
                        a:place(i, box.x, box.y + dy)
                    end
                end,
            }
            return Layout { children = children }
        end
        return plane
    end
end

return function(F)
    install_plane(F)
    F.viewport = F.layout {
        properties = { x = 0, y = 0, scroll_x = false, scroll_y = false },
        measure = function(m)
            local w = m.props.scroll_x and "intrinsic" or nil
            local h = m.props.scroll_y and "intrinsic" or nil
            local cw, ch = m:measure(1, w, h)
            return m.width or cw, m.height or ch
        end,
        arrange = function(a)
            a:clip()
            a:place(1, a.props.x, a.props.y)
        end,
    }
    F.panel = F.layout {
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
                    require("forma.standard.layout.corners")(love.graphics,c)
                else
                    love.graphics.rectangle("fill", 0, 0, c.width, c.height, c.radius, c.radius)
                end
            end
            if c.key ~= "" then region(c.key, 0, 0, c.width, c.height) end
        end,
    }
end
