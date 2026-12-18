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
end
