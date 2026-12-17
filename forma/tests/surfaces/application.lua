-- Build both primitives with public APIs only. The host owns shader
-- policy and LÖVE operations, including the premultiplied opacity fallback.
local F = require("forma")
local App = {}

function App.material(spec)
    return F.surface {
        padding = spec.padding,
        draw = function(pose, surface, borrow)
            local shader = spec.shader
            if F.is_asset(shader) then shader = borrow(shader):get() end
            local alpha = pose.opacity
            if shader then
                local fields = spec.uniforms(pose, surface)
                for name, value in pairs(fields) do shader:send(name, value) end
            elseif spec.fallback then
                alpha = alpha * spec.fallback(pose, surface)
            end
            local g = love.graphics
            g.setShader(shader)
            g.setColor(alpha, alpha, alpha, alpha)
            g.draw(surface.canvas)
        end,
    }
end

App.sprite = F.visual {
    properties = {
        frame = 1,
        source = F.property { type = "sheet", default = false,
            check = function(v) return v == false or F.is_asset(v, "sheet") end },
    },
    measure = function(m) return m:resource(m.props.source):dimensions() end,
    draw = function(c, _, _, borrow)
        local texture = borrow(c.source)
        love.graphics.draw(texture:get(), texture:quad(c.frame))
    end,
}

return App
