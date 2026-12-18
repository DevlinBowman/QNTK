-- Bind a Strata route to the optional screen controls. The original
-- declaration remains usable on a headless player surface.
local Selection = require("qntk.interaction.selection")
local Input = require("qntk.interaction.input")

local function bind(route)
    local adapter = {}
    function adapter:selection(match)
        return Selection.new(match,route:fields())
    end
    function adapter:input(match,options)
        return Input.new(self:selection(match),options or {})
    end
    return setmetatable(adapter,{__index=route})
end

return bind
