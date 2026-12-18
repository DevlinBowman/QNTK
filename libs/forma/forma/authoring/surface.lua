-- Expose a bounded retained source to a public replay callback. The
-- application may implement the entire effect with native LÖVE operations.
local Handles = require("forma.foundation.handles")
local wrap, read = Handles.family("Forma surface", {})
local Surface = {}

function Surface.new(spec)
    local pad = spec.padding or 0
    assert(type(pad) == "number" and pad >= 0 and pad % 1 == 0, "invalid surface padding")
    assert(type(spec.draw) == "function", "surface.draw requires a function")
    return wrap { draw = spec.draw, padding = pad }
end

function Surface.assign(node, handle)
    assert(node.projected, "a material requires a projected layout")
    node.material = assert(read(handle), "expected a Forma surface")
    node.surface = handle
end

return Surface
