-- Preserve ordered displacement pairs as data. The consuming rule chooses
-- the coordinate frame and whether to rotate them.
local offsets = require("lua.standard.space.patterns.offsets")
local Symbols = require("lua.standard.symbols")
local args = require("lua.authoring.arguments")
local M = {}

function M.check(pair,path)
    local x,y = offsets.pair(pair,path)
    return {x,y}
end

function M.Offset(dx,dy)
    return M.check({dx,dy},"Offset")
end

function M.Offsets(name)
    return args.call(name,function(points)
        offsets.validate(points,name)
        return Symbols.define("Pattern",name,{offsets=points})
    end)
end

return args.exports("Q.",M)
