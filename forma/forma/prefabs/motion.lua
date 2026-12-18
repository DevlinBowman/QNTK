-- Opt into authored motion without installing any behavior on Forma.
-- Every exported constructor exposes its own parameter defaults.
local motion = {
    kind=require("forma.prefabs.motion.recipe").kind,
    input=require("forma.prefabs.inputs").input,
    ease=require("forma.prefabs.motion.ease"),
    define=require("forma.prefabs.motion.recipe").define,
    mix=require("forma.prefabs.motion.recipe").mix,
    rebound=require("forma.prefabs.motion.rebound"),
    leap=require("forma.prefabs.motion.leap"),
}
local families = {
    "drag","handling","elastic","momentum","reaction","ambient","trajectories","travel",
}
for _,family in ipairs(families) do
    for name,constructor in pairs(require("forma.prefabs.motion."..family)) do
        assert(not motion[name],"duplicate motion "..name)
        motion[name] = constructor
    end
end
return motion
