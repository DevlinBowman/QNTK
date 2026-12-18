-- Movement use and replacement are independent inputs to one Move.
-- Standard chess needs only promotion and keeps its original signature.
local a = require("lua.author")
local D = require("lua.standard.definition")
local Movers = require("rules.movers")
local Promotion = require("rules.promotion")
local source,target = a.arg("source"),a.arg("target")
local option,promotion = a.arg("option"),a.arg("promotion")
local coords = "source:ref target:ref"
local M = {fields={},selectors={},params=coords,movement=option,promotion=promotion}

local function choice(name,selector)
    M.fields[#M.fields+1] = name
    M.selectors[name] = selector
    M.params = M.params.." "..name..":int"
end

if Movers.manual then
    choice("option",function(_,_,from,_,view)
        return Movers.options(math.abs(view.board[from])) or {0}
    end)
end
choice("promotion",function(session,_,from,to,view)
    return Promotion.options(math.abs(view.board[from]),session:get(to,"rank"))
end)

function M.valid()
    local valid = Promotion.valid(a.get(source,"kind"),a.get(target,"rank"),promotion)
    if not Movers.manual then return valid end
    return a.both(Movers.validChoice(option,a.eq(option,0)),valid)
end

function M.validate()
    if Movers.manual then return a.invoke("ValidateMove",source,target,option,promotion) end
    return a.invoke("ValidateMove",source,target,promotion)
end

function M.describe(row,kind,application)
    if Movers.manual then row.movement = Movers.describe(kind,row.option,application) end
end

function M.fact()
    local params = coords.." promotion:int piece:int unit:int step:event"
    if Movers.manual then params = params.." option:int" end
    return D.fact("Moved",params)
end

function M.record()
    local piece,unit,step = a.var("piece"),a.var("unit"),a.var("step")
    if Movers.manual then return a.emit("Moved",source,target,promotion,piece,unit,step,option) end
    return a.emit("Moved",source,target,promotion,piece,unit,step)
end

return M
