-- Bind named movement abilities and promotion choices to the piece.
-- Shared geometry in the data resolves to one Strata pattern per piece.
local Std = require("lua.standard")

local function movement(Chess)
    local patterns = {}
    local lines = Std.ParameterMany(function(name,path)
        return assert(Chess.grid[name],path.." unknown grid pattern "..tostring(name))
    end)
    local function pattern(points,path)
        if not patterns[points] then
            if type(points[1])=="string" then
                patterns[points] = lines(points,path)
            else
                patterns[points] = Std.Space.Offsets(path)(points)
            end
        end
        return patterns[points]
    end
    return Std.ParameterMany(function(entry,path)
        local name,inputs = entry,{}
        if type(entry)=="table" then
            name,inputs = next(entry)
            assert(type(inputs)=="table" and not next(entry,name),path.." expected one move")
        end
        local action = Chess.Move[name]
        assert(type(action)=="table" and action.symbol,path.." unknown move "..tostring(name))
        local fields = {}
        for key,value in pairs(inputs) do
            if key=="pattern" then value = pattern(value,path..".pattern")
            elseif type(value)=="string" then value = assert(Chess[value],path.." unknown "..value) end
            fields[key] = value
        end
        return action(fields)
    end)
end

local function prepare(Chess)
    return function(name,entry,resolve)
        if entry.appearance==nil then entry.appearance = Chess.sprites[name:lower()] end
        if entry.movement~=nil then
            entry.movement = movement(Chess)(entry.movement,name..".movement")
        end
        if entry.promotion~=nil then
            local promotion = entry.promotion
            promotion.when = assert(Chess[promotion.when],name.." unknown promotion condition")
            promotion.choices = Std.ParameterMany(resolve)(promotion.choices,name..".promotion.choices")
            entry.promotion = Chess.Promote(promotion)
        end
        return entry
    end
end

-- Derive the available sprite references from the same named piece data.
-- Promotion checks run once the Piece and Promote contracts both exist.
return function(Chess,pieces)
    local sprites,appearances = {},{}
    for key in pairs(pieces) do
        local name = key:lower()
        local sheet = Std.Symbol("Appearance",name,{path="assets/Chess Pieces/"..name..".png"})
        sprites[name] = sheet
        appearances[#appearances+1] = sheet
    end
    local function check(value,path)
        return Chess.Piece.check(value,path)
    end
    return {
        sprites=sprites, appearance=Std.ParameterOneOf(appearances),
        check=check, prepare=prepare(Chess),
    }
end
