-- A program without an authored owner gets the same local identity in the
-- generated use graph and its admission check. Rules have no callable entry.
local kinds={command="Command",interrupt="Interrupt",procedure="Procedure",rule="Rule"}

return function(def)
    local kind=kinds[def.kind] or "Program"
    local name=kind=="Program" and def.kind.."."..def.name or def.name
    local id=kind.."."..name
    return id,kind,name
end
