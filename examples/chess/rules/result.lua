-- Adjudicate local play from the legal replies and public position.
local B = require("rules.board")
local function insufficient(board)
    local bishops, knights = 0, 0
    local color
    for id=3,66 do
        local kind = math.abs(board[id])
        if kind==B.bishop then
            local square = id-3
            local shade = (square%8 + math.floor(square/8))%2
            if color and shade~=color then return false end
            color, bishops = shade, bishops+1
        elseif kind==B.knight then
            knights = knights+1
        elseif kind~=0 and kind~=B.king then
            return false
        end
    end
    return knights==0 or (knights==1 and bishops==0)
end

return function(view,routes)
    if #routes==0 then return view.check and "Checkmate" or "Stalemate" end
    if insufficient(view.board) then return "Draw by material" end
    if view.quiet>=100 then return "50-move draw" end
end
