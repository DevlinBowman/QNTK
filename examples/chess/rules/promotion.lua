-- Compile the declared replacement ranks and choices once for both
-- move admission and the list of proposals shown to the player.
local Occupant = require("rules.occupant")
local Std = require("lua.standard")
local a = Std.Author
local B = require("rules.board")
local Chess = require("chess")
local promotions,ordinary = {},{0}
local M = {}

local function compile(code,piece)
    local promotion = piece.promotion
    assert(#promotion.choices>0,piece.name..".promotion requires a choice")
    local choices = Std.Options(promotion.choices,function(replacement)
        local id = Chess.Piece:code(replacement)
        assert(id~=code and id~=B.king,piece.name..".promotion invalid choice "..replacement.name)
        return id
    end)
    return {ranks=Std.Options(promotion.when.ranks),choices=choices}
end

local pieces = Chess.Piece:items()
for code,piece in ipairs(pieces) do
    if piece.promotion then promotions[code] = compile(code,piece) end
end

function M.valid(kind,rank,choice)
    local needed,valid
    for code in ipairs(pieces) do
        local rule = promotions[code]
        if rule then
            local applies = a.both(a.eq(kind,code),rule.ranks:test(rank))
            local allowed = a.both(applies,rule.choices:test(choice))
            needed = needed and a.either(needed,applies) or applies
            valid = valid and a.either(valid,allowed) or allowed
        end
    end
    if not needed then return a.eq(choice,0) end
    return a.either(valid,a.both(a.negate(needed),a.eq(choice,0)))
end

function M.options(kind,rank)
    local rule = promotions[kind]
    if rule and rule.ranks:contains(rank) then return rule.choices:values() end
    return ordinary
end

function M.apply(target,choice)
    return a.when(a.lt(0,choice),{a.set(Occupant.at(target),Occupant.kind,choice)})
end

return M
