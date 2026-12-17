-- Index the player's decision once per turn. Only the current side can be
-- blocked, and all four promotion choices share a single destination.
local Guide = {}

function Guide.index(match)
    local guide = {pieces={},mobile=0,blocked=0,attacked=0}
    local view = match.view
    for id=3,66 do
        local value = view.board[id]
        if value~=0 then
            local own = (value>0)==(view.turn==1)
            guide.pieces[id] = {id=id,value=value,active=own and not match.result,
                attackers=view.attacks[id],moves=0,targets={}}
            if view.attacks[id] then guide.attacked = guide.attacked+1 end
        end
    end
    for _,route in ipairs(match.routes) do
        local move = route.data
        local piece = guide.pieces[move.from]
        local choices = piece.targets[move.to] or {}
        choices[move.promotion] = route
        piece.targets[move.to] = choices
        piece.moves = piece.moves+1
    end
    for _,piece in pairs(guide.pieces) do
        if piece.active then
            piece.mobility = piece.moves>0 and "mobile" or "blocked"
            guide[piece.mobility] = guide[piece.mobility]+1
        end
    end
    return guide
end

function Guide.preview(match,route)
    local nextView = match:preview(route)
    if not nextView then return end
    local move = route.data
    return {from=move.from,id=move.to,check=nextView.check,
        attackers=nextView.attacks[move.to],promotion=move.promotion,movement=move.movement}
end

return Guide
