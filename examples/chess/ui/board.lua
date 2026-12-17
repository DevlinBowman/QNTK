-- Compose the board from Forma buttons. Paint only the current public
-- position, the indexed move choices and the player's temporary preview.
local F = require("forma")
local B = require("rules.board")
local piece = require("ui.pieces")
local markers = require("ui.markers")
local g = love.graphics

local function background(input,id)
    local view = input.match.view
    local last = view.moves[#view.moves]
    local file,rank = (id-3)%8,math.floor((id-3)/8)
    local value = view.board[id]
    if (file+rank)%2==1 then g.setColor(.89,.89,.78) else g.setColor(.35,.55,.49) end
    g.rectangle("fill",0,0,80,80)
    if view.check and value==(view.turn==1 and B.king or -B.king) then
        g.setColor(.95,.34,.22,.86)
    elseif input.selected==id then
        g.setColor(1,.71,.25,.88)
    elseif last and (last.from==id or last.to==id) then
        g.setColor(.99,.85,.33,.46)
    else return end
    g.rectangle("fill",0,0,80,80)
end

local function highlight(input,id)
    local focus = input.preview or input.focus
    if not focus then return end
    if focus.id==id then
        local threatened = input.danger and focus.attackers
        return markers.outline(threatened and markers.coral or markers.mint)
    end
    if input.danger and focus.attackers then
        for _,source in ipairs(focus.attackers) do
            if source==id then return markers.outline(markers.coral) end
        end
    end
end

local function square(input,id)
    background(input,id)
    local info = input.guide.pieces[id]
    if info then
        piece(info.value)
        if input.mobility and info.mobility then markers.draw(info.mobility,11,69) end
        if input.danger and info.attackers then markers.draw("danger",68,12) end
    end
    if input.targets[id] then
        g.setColor(.04,.22,.2,.66)
        g.setLineWidth(4)
        if info then g.circle("line",40,40,36)
        else g.circle("fill",40,40,10) end
    end
    highlight(input,id)
end

return function(input)
    local Cell = F.button {draw=function(c) square(input,tonumber(c.id:sub(2))) end}
    local board = {}
    for rank=8,1,-1 do
        local row = {}
        for file=1,8 do
            row[file] = Cell {id="s"..B.square(file,rank),width=80,height=80}
        end
        board[#board+1] = F.row(row)
    end
    return F.column(board)
end
