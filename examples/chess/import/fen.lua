-- Translate a trusted FEN fixture into the same named ranks as the opening.
-- Imported rights affect initial rook eligibility only.
local Chess = require("chess")
local notation = require("rules.notation")
local names = {}
for _,piece in ipairs(Chess.Piece:items()) do
    local letter = notation.letter(piece.name)
    assert(not names[letter],"duplicate FEN letter "..letter)
    names[letter] = piece.name
end

local function place(position,rank,file,letter,rights)
    local name = assert(names[letter:upper()],"unknown FEN piece "..letter)
    local white = letter==letter:upper()
    local ranks = white and position.white or position.black
    ranks[rank] = ranks[rank] or {}
    ranks[rank][file] = name
    if name=="Rook" then
        local flag = file==1 and "Q" or file==Chess.grid.width and "K"
        if not flag or not rights:find(white and flag or flag:lower(),1,true) then
            position.moved[rank] = position.moved[rank] or {}
            position.moved[rank][file] = true
        end
    end
end

return function(text)
    local placement,active,rights,target,quiet = text:match("^(%S+) ([wb]) (%S+) (%S+) (%d+)")
    assert(placement,"invalid FEN")
    local position = {white={},black={},moved={},turn=active=="w" and 1 or 2,quiet=tonumber(quiet)}
    if target~="-" then position.enPassant=target end
    local rank = Chess.grid.height
    for row in placement:gmatch("[^/]+") do
        local file = 1
        for letter in row:gmatch(".") do
            local skip = tonumber(letter)
            if not skip then place(position,rank,file,letter,rights) end
            file = file + (skip or 1)
        end
        assert(file==Chess.grid.width+1,"invalid rank")
        rank = rank-1
    end
    assert(rank==0,"invalid number of ranks")
    return position
end
