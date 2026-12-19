-- Describe the focused piece or hypothetical move using only published
-- attacks and legal choices. A projected move never changes the turn.
local B = require("ui.coordinates")
local names = B.pieceNames

local function sources(attackers)
    if not attackers then return "Not under direct attack" end
    local squares = {}
    for i=1,math.min(4,#attackers) do squares[i] = B.name(attackers[i]) end
    local extra = #attackers>4 and " +"..(#attackers-4) or ""
    return "Attacked by "..table.concat(squares,", ")..extra
end

local function preview(move)
    local title = "Preview   "..B.name(move.from).." – "..B.name(move.id)
    local detail = move.check and "Gives check" or "Ready to play"
    if move.movement then
        local upgrade = move.promotion>0 and " · "..names[move.promotion] or ""
        detail = move.movement..upgrade..(move.check and " · check" or "")
    elseif move.promotion>0 then
        detail = "Promote to "..names[move.promotion]..(move.check and " · check" or "")
    end
    return title,detail,sources(move.attackers),move.attackers
end

local function inspect(info,finished)
    local side = B.playerNames[info.value>0 and 1 or 2]
    local title = side.." "..names[math.abs(info.value)].."   "..B.name(info.id)
    local detail
    if finished then detail = "Game over"
    elseif not info.active then detail = "Waiting for next turn"
    elseif info.moves==0 then detail = "No legal moves"
    elseif info.moves==1 then detail = "1 legal move"
    else detail = info.moves.." legal moves" end
    return title,detail,sources(info.attackers),info.attackers
end

return function(input)
    local match = input.match
    if input.preview then return preview(input.preview) end
    if input.focus then return inspect(input.focus,match.result) end
    if match.view.check then
        for _,info in pairs(input.guide.pieces) do
            if math.abs(info.value)==B.king and info.attackers then
                return inspect(info,match.result)
            end
        end
    end
    if match.result then return "Game over","Hover to inspect pieces" end
    return "Inspect a piece","Hover to see attackers", "Select to see legal moves"
end
