-- Adjudicate local play from the legal replies and public position.
local Board = require("rules.board")
local Clock = require("rules.clock")
local function insufficient(board)
    local bishops, knights = 0, 0
    local color
    for id=Board.first,Board.last do
        local kind = math.abs(board[id])
        if kind==Board.bishop then
            local shade = Board.shade(id)
            if color and shade~=color then return false end
            color, bishops = shade, bishops+1
        elseif kind==Board.knight then
            knights = knights+1
        elseif kind~=0 and kind~=Board.king then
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
