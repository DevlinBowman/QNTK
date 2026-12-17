-- Assemble explicit clock and pending declarations before the match gates
-- gameplay commands. A named reference always points into the existing book.
local D=require("lua.standard.definition")

local function includeClock(game,clock)
    local rows=clock.stages
    assert(rows and clock.records and clock.records[clock.name]==rows,"expected a clock")
    local installed=game.records and game.records[clock.name]
    if not installed then return D.compose(game,clock) end
    for key,row in pairs(rows) do
        assert(installed[key]==row,"conflicting match clock "..clock.name)
    end
    return game
end

return function(game,input)
    local spec={}
    for key,value in pairs(input) do spec[key]=value end
    local clock,pending=spec.clock,spec.pending
    if type(clock)=="table" then
        game=includeClock(game,clock)
        spec.clock=clock.name
        spec.scope=spec.scope or clock.subject
    end
    if type(pending)=="table" then
        game=require("lua.standard.pending").include(game,pending)
        spec.pending=pending.name
    end
    return game,spec
end
