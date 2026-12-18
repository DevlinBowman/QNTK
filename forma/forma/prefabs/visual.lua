-- Import palette-preserving visual feedback independently of scene
-- motion. These recipes install no callbacks or default artwork.
local V = {input=require("forma.prefabs.inputs").input}
for _,family in ipairs({"sprite","particles"}) do
    for name,constructor in pairs(require("forma.prefabs.visual."..family)) do
        V[name] = constructor
    end
end
return V
