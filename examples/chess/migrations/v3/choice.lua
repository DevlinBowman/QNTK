-- Restore the frozen chess-v3 rulebook solely for verified migration.
-- A Move has one public choice. Its source determines whether the
-- choice selects a movement use or a promotion. Record the actual upgrade.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Movers = require("migrations.v3.movers")
local Promotion = require("migrations.v3.promotion")
local source,target = a.arg("source"),a.arg("target")
local field = Movers.manual and "option" or "promotion"
local input = a.arg(field)
local coords = "source:ref target:ref "
local M = {field=field,input=input,params=coords..field..":int"}

function M.valid()
    local promotion = Promotion.valid(a.get(source,"kind"),a.get(target,"rank"),input)
    return Movers.validChoice(input,promotion)
end

function M.options(kind,rank)
    return Movers.options(kind) or Promotion.options(kind,rank)
end

-- The same owner that selects the argument domain supplies its public
-- meaning. The numeric key alone cannot tell a move from a replacement.
function M.describe(row,kind,application)
    if not Movers.manual then return end
    row.movement = Movers.describe(kind,row.option,application)
    row.promotion = row.movement and 0 or row.option
end

function M.promotion(body)
    if not Movers.manual then return input end
    body[#body+1] = a.let("promotion",0)
    body[#body+1] = a.when(a.negate(Movers.manual),{a.assign("promotion",input)})
    return a.var("promotion")
end

function M.fact()
    local params = coords.."promotion:int piece:int unit:int step:event"
    if Movers.manual then params = params.." option:int" end
    return D.fact("Moved",params)
end

function M.record(promotion)
    local piece,unit,step = a.var("piece"),a.var("unit"),a.var("step")
    if Movers.manual then return a.emit("Moved",source,target,promotion,piece,unit,step,input) end
    return a.emit("Moved",source,target,promotion,piece,unit,step)
end

return M
