-- The v3 and v4 fingerprints include the integer slot on Advance but
-- predate its published range. Reproduce that record on a detached catalog.
local records = require("lua.standard.symbols.records")
return function(graph)
    local legacy = records.assembly(graph)
    local advance = legacy.nodes["Action.Advance"].contract
    advance.literalConstraints = nil
    return legacy
end
