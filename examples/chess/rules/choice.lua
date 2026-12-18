-- Declare each player choice once. The route, validation call and Moved
-- payload follow the declared inputs, including optional movement selection.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Movers = require("rules.movers")
local Promotion = require("rules.promotion")
local source,target = a.arg("source"),a.arg("target")
local coords = require("rules.movement").Reachable.params
local unpackValues = table.unpack or rawget(_G,"unpack")
local M = {fields={},selectors={},params=coords}

local function choice(name,selector)
    M.fields[#M.fields+1] = name
    M.selectors[name] = selector
    M.params = M.params.." "..name..":int"
    return a.arg(name)
end

if Movers.manual then
    M.movement = choice("option",function(_,_,from,_,view)
        return Movers.options(math.abs(view.board[from])) or {0}
    end)
end
M.promotion = choice("promotion",function(session,_,from,to,view)
    return Promotion.options(math.abs(view.board[from]),session:get(to,"rank"))
end)
M.rejection = M.movement and "invalid move choice" or "invalid promotion"

function M.valid()
    local valid = Promotion.valid(a.get(source,"kind"),a.get(target,"rank"),M.promotion)
    if not M.movement then return valid end
    return a.both(Movers.validChoice(M.movement,a.eq(M.movement,0)),valid)
end

function M.validate(definition)
    local args = {}
    for i,key in ipairs(D.parameters(definition.params)) do args[i] = a.arg(key) end
    return D.invoker(definition)(unpackValues(args))
end

function M.describe(row,kind,application)
    if M.movement then row.movement = Movers.describe(kind,row.option,application) end
end

-- Preserve the public v6 fact order even when a variant adds a choice.
local result = coords.." promotion:int piece:int unit:int step:event"
M.Moved = D.fact("Moved",M.movement and result.." option:int" or result)
function M.record()
    local fields = {piece=a.var("piece"),unit=a.var("unit"),step=a.var("step")}
    for _,key in ipairs(D.parameters(M.params)) do fields[key] = a.arg(key) end
    return D.emit(M.Moved,fields)
end

return M
