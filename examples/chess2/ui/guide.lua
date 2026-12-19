-- Combine published attack information with the number of selectable
-- moves to describe the current position for the board and panel.
local Board = require("ui.coordinates")
local Guide = {}

function Guide.index(match,selection)
    local guide = {pieces={},mobile=0,blocked=0,attacked=0}
    local view = match.view
    for id=Board.first,Board.last do
        local value = view.board[id]
        if value~=0 then
            local own = (value>0)==(view.turn==1)
            guide.pieces[id] = {id=id,value=value,active=own and not match.result,
                attackers=view.attacks[id],moves=selection:count(id)}
            if view.attacks[id] then guide.attacked = guide.attacked+1 end
        end
    end
    for _,piece in pairs(guide.pieces) do
        if piece.active then
            piece.mobility = piece.moves>0 and "mobile" or "blocked"
            guide[piece.mobility] = guide[piece.mobility]+1
        end
    end
    return guide
end

function Guide.preview(preview)
    if not preview then return end
    local move,view = preview.row.data,preview.view
    return {from=move.from,id=move.to,check=view.check,
        attackers=view.attacks[move.to],promotion=move.promotion,movement=move.movement}
end

return Guide
