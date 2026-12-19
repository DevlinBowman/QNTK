-- Use the command signature for admission, route inputs and the Moved fact.
-- Only games with a selectable movement add the extra option.
local Std = require("lua.standard")
local a = Std.Author
local Grid = require("rules.grid")
local Occupant = require("rules.occupant")
local Movement = require("rules.movement")
local Promotion = require("rules.promotion")
local coords = Movement.Reachable.params
local source,target = Grid.source,Grid.target
local kind,rank = a.get(Occupant.at(source),Occupant.kind),a.get(target,Grid.y)
local unpackValues = table.unpack or rawget(_G,"unpack")
local Choice = {fields={},selectors={},params=coords}

local function choice(name,selector)
    Choice.fields[#Choice.fields+1] = name
    Choice.selectors[name] = selector
    Choice.params = Choice.params.." "..name..":int"
    return a.arg(name)
end

if Movement.manual then
    Choice.movement = choice("option",function(session,_,from)
        return Movement.options(Occupant.read(session,from,Occupant.kind)) or {0}
    end)
end
Choice.promotion = choice("promotion",function(session,_,from,to)
    return Promotion.options(Occupant.read(session,from,Occupant.kind),session:get(to,Grid.y))
end)

Choice.performMovement = Movement.apply
Choice.applyPromotion = Promotion.apply(target,Choice.promotion)

local valid = Promotion.valid(kind,rank,Choice.promotion)
if Choice.movement then
    local option = Choice.movement
    valid = a.both(Movement.validChoice(option),valid)
end
Choice.requireValid = a.guard(valid,Choice.movement and "invalid move choice" or "invalid promotion")

function Choice.describe(row,piece,application)
    if Choice.movement then row.movement = Movement.describe(piece,row.option,application) end
end

-- Remember the original occupant before transfer or promotion changes it.
Choice.remember = Std.Steps(
    a.let("piece",kind), a.let("unit",a.get(Occupant.at(source),Occupant.unit)),
    a.let("step",a.opening()), a.let("square",target)
)
local result = coords.." promotion:int piece:int unit:int step:event"
Choice.Moved = Std.Fact("Moved",Choice.movement and result.." option:int" or result)
local args = {}
local fields = {piece=a.var("piece"),unit=a.var("unit"),step=a.var("step")}
for i,key in ipairs(Std.Parameters(Choice.params)) do
    args[i] = a.arg(key)
    fields[key] = args[i]
end
Choice.record = Std.Emit(Choice.Moved,fields)
function Choice.validate(definition)
    return Std.Invoker(definition)(unpackValues(args))
end

return Choice
