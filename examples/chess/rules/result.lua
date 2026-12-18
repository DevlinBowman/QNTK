-- Adjudicate local play from the legal replies and public position.
local Board = require("rules.board")
local Clock = require("rules.clock")
local material = require("chess").roster.material
local function insufficient(board)
    local bishops, knights = 0, 0
    local color
    for id=Board.first,Board.last do
        local policy = material[math.abs(board[id])]
        if policy=="bishop" then
            local shade = Board.shade(id)
            if color and shade~=color then return false end
            color, bishops = shade, bishops+1
        elseif policy=="knight" then
            knights = knights+1
        elseif policy=="sufficient" then
            return false
        end
    end
    return knights==0 or (knights==1 and bishops==0)
end

return function(view,routes)
    if #routes==0 then return view.check and "Checkmate" or "Stalemate" end
    if insufficient(view.board) then return "Draw by material" end
    if view.quiet>=Clock.limit then return "50-move draw" end
end
