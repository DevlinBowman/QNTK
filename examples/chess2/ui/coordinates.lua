-- Use the setup's actual square IDs for input, notation and sprite labels.
local C = require("chess")
local grid = C.grid
local B = {width=grid.width,height=grid.height,playerNames={"White","Black"},pieceNames={}}
local ids,names,letters = {},{},{}
function B.bind(session)
    for _,id in ipairs(session:query(1,C.Board.cells,{})) do
        local name = string.char(96+session:get(id,grid.x))..session:get(id,grid.y)
        assert(not ids[name] or ids[name]==id,"changed square identity")
        ids[name],names[id] = id,name
        B.first,B.last = B.first or id,id
    end
end
for code,piece in ipairs(C.Piece:items()) do
    local name = piece.name:lower()
    B[name],B.pieceNames[code] = code,name
    letters[code] = piece==C.Knight and "N" or piece.name:sub(1,1)
end

function B.id(name) return assert(ids[name]) end
function B.name(id) return assert(names[id]) end
function B.letter(kind) return letters[kind] or "" end
function B.square(file,rank) return B.id(string.char(96+file)..rank) end
return B
