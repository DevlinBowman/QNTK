-- A button owns its entire painted box. The child only supplies content,
-- so changing the text, icon or alignment cannot shrink the target.
local Definition = require("forma.authoring.definition")
local function eligible(owner,key)
    return not owner:property("disabled") and owner:property("id") == key
end

return function(F)
    function F.button_state(c)
        if c.disabled then return "disabled" end
        if c.pressed then return "pressed" end
        if c.selected then return "selected" end
        if c.hovered then return "hovered" end
        if c.focused then return "focused" end
        return "normal"
    end

    function F.button(spec)
        local properties = {
            id = "", disabled = false, selected = false, hovered = false, select_on_hover = false,
        }
        for key, value in pairs(spec.properties or {}) do
            assert(properties[key] == nil, "reserved button property " .. key)
            properties[key] = value
        end
        local draw, states = spec.draw, spec.states
        local Button = F.layout {
            properties = properties,
            measure = spec.measure or function(m)
                assert(m.count <= 1, "wrap button content in a single layout")
                if m.count == 0 then return m.width or 0, m.height or 0 end
                local w, h = m:measure(1)
                return m.width or w, m.height or h
            end,
            arrange = spec.arrange or function(a)
                if a.count == 0 then return end
                local w, h = a:size(1)
                a:place(1, (a.width - w) / 2, (a.height - h) / 2)
            end,
            draw = function(c, region, plan, resources)
                local state = states and F.button_state(c)
                local painter = states and (states[state] or states.normal) or draw
                if painter then painter(c, plan, resources, state) end
                if c.id ~= "" and not c.disabled then
                    region(c.id, 0, 0, c.width, c.height, "action")
                end
            end,
        }
        if spec.drag then Button = F.draggable(Button,spec.drag) end
        return Definition.action(Button, eligible)
    end
end
