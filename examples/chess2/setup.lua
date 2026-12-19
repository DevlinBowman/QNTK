-- Place one member per starting square. A puzzle may supply its own two armies.
local S = require("strata").Std
local C = require("chess")
local grid, board = C.grid, C.Board
local home = {C.Rook,C.Knight,C.Bishop,C.Queen,C.King,C.Bishop,C.Knight,C.Rook}

local function opening(setup)
    local armies = {{},{}}
    for x,piece in ipairs(setup.home) do
        local file = string.char(96+x)
        armies[1][file.."1"], armies[2][file.."8"] = piece, piece
        armies[1][file.."2"], armies[2][file.."7"] = setup.pawn, setup.pawn
    end
    return armies
end

local function coordinates(name)
    assert(type(name)=="string" and name:match("^[a-h][1-8]$"),"invalid square")
    return name:byte()-96, tonumber(name:sub(2))
end

local function place(setup,position)
    position = position or {}
    local armies = position.armies or opening(setup)
    local turn = position.turn or setup.first
    assert(turn==1 or turn==2,"invalid turn")
    local entities = {{id=1,Turn=turn,quiet=position.quiet or 0,forward=1,home=1},{id=2,forward=-1,home=8}}
    grid:populate(entities)
    local occupied = {}
    for side=1,2 do
        local king = 0
        local names = {}
        for square in pairs(armies[side]) do names[#names+1] = square end
        table.sort(names)
        for _,square in ipairs(names) do
            assert(not occupied[square],"duplicate square "..square)
            occupied[square] = true
            local piece = armies[side][square]
            if piece==C.King then king=king+1 end
            local x,y = coordinates(square)
            local id = #entities+1
            entities[id] = {
                id=id, file=x, rank=y, side=side, kind=C.Piece:code(piece),
                [board.field.name]=true, unmoved=not (position.moved and position.moved[square]),
            }
        end
        assert(king==1,"each player needs one king")
    end
    return entities
end

C.Setup = S.Executable("Rule","Setup",{first=1, home=home, pawn=C.Pawn, build=place})
return coordinates
