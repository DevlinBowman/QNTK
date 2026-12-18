-- Show the active player's turn, move pairs and declared choices. This
-- panel reads the same public view as the squares.
local F = require("forma")
local B = require("rules.board")
local Keys = require("ui.keys")
local inspect = require("ui.inspect")
local markers = require("ui.markers")
local g = love.graphics
local light, muted, gold = {1,.96,.85}, {.65,.76,.72}, {1,.79,.4}
local dark = {.066,.14,.145}
local text = require("ui.text")

local choices = require("rules.route"):fields().choices
local function movementChoice(selection)
    local branch = selection.cursor[selection.order[1]]
    return choices[branch.depth-2]=="option"
end

local function status(input)
    local match = input.match
    local view = match.view
    local side = B.playerNames[view.turn]
    local title = match.result or (side.." to move")
    local white = view.turn==1
    local backdrop = white and light or {.035,.084,.09}
    local ink = white and dark or light
    g.setColor(view.check and markers.coral or muted)
    g.rectangle("fill",0,85,240,54,9)
    g.setColor(match.result and gold or backdrop)
    g.rectangle("fill",2,87,236,50,7)
    if match.result then
        text(title,16,13,103,dark,214)
    else
        g.setColor(ink)
        g.circle("fill",25,112,12)
        g.setColor(backdrop)
        g.circle("fill",25,112,9)
        text(title,14,46,104,ink,185)
    end
    local total = #match.routes
    local hint = total..(total==1 and " legal move" or " legal moves")
    if match.result=="Checkmate" then hint = B.playerNames[3-view.turn].." wins"
    elseif match.result then hint = "Game drawn"
    elseif input.move.order then
        hint = movementChoice(input.move) and "Choose move" or "Promote to"
    elseif view.check then hint = "In check  ·  "..hint end
    text(hint,12,0,152,view.check and markers.coral or gold,240)
end

local function switch(input,region,key,y)
    local enabled = input[key]
    g.setColor(enabled and markers.mint or {.27,.37,.36})
    g.rectangle("fill",209,y-9,31,18,9)
    g.setColor(dark)
    g.circle("fill",enabled and 231 or 218,y,6.5)
    region(key,0,y-14,240,28,"action")
end

local function overlays(input,region)
    local guide = input.guide
    if not input.match.result then
        markers.draw("mobile",10,192)
        text(guide.mobile.." can move",9,24,187,light,85)
        markers.draw("blocked",121,192)
        text(guide.blocked.." blocked",9,134,187,light,70)
        switch(input,region,"mobility",192)
    end
    markers.draw("danger",10,222)
    text(guide.attacked.." attacked",10,25,216,light,175)
    switch(input,region,"danger",222)
    text("Animations",10,25,246,light)
    switch(input,region,"animations",252)
    text("Pixel grid",10,25,276,light)
    local label = input.pixelMode:gsub("^%l",string.upper)
    g.setColor(markers.mint)
    g.rectangle("fill",156,272,84,20,6)
    text(label,10,198-#label*5,277,dark)
    region("pixelMode",0,268,240,28,"action")
end

local function inspector(input)
    local title,detail,attacks,danger = inspect(input)
    text(title,14,0,314,light,240)
    text(detail,11,0,337,muted,240)
    if attacks then text(attacks,11,0,357,danger and markers.coral or muted,240) end
end

local function notation(move)
    local suffix = (move.movement and " "..move.movement or "")..B.letter(move.promotion)
    return B.name(move.from).." – "..B.name(move.to)..suffix
end

local function history(moves)
    text("RECENT MOVES",12,0,394,muted)
    if #moves==0 then return text("No moves yet",12,0,429,muted) end
    local first = math.max(1,math.ceil(#moves/2)-3)
    for i=first*2-1,#moves do
        local row = math.ceil(i/2)
        local y = 425+(row-first)*28
        if i%2==1 then text(tostring(row)..".",11,0,y,muted,36) end
        text(notation(moves[i]),12,i%2==1 and 41 or 145,y,i==#moves and gold or light,95)
    end
end

local function header(input,region)
    text("QNTK  /  LOCAL PLAY",12,0,2,gold,240)
    text("Chess",40,0,24,light)
    g.setColor(.23,.34,.32)
    g.rectangle("fill",0,381,240,1)
    g.rectangle("fill",0,302,240,1)
    status(input)
    if input.move.order then
        for i,kind in ipairs(input.move.order) do
            local x = (i-1)*62
            g.setColor(gold)
            g.rectangle("fill",x,183,54,41,6)
            local move = input.move.cursor[kind].sample.data
            if movementChoice(input.move) then text(move.movement,12,x+4,197,dark,46)
            else text(B.letter(kind),16,x+19,195,dark) end
            region(Keys.promotion(kind),x,183,54,41,"action")
        end
    else
        overlays(input,region)
    end
    inspector(input)
    history(input.match.view.moves)
    if input.error then text("Save failed · "..input.error,11,0,543,gold,240)
    elseif input.confirm then text("Replace this game?",12,0,543,gold,240)
    elseif #input.match.view.moves>0 then text("Saved locally",12,0,543,muted) end
end

return function(input)
    local Info = F.visual { width=240,height=590,draw=function(_,region) header(input,region) end }
    local Action = F.button {draw=function(c)
        local reset = c.id=="new"
        local label = reset and (input.confirm and "Confirm" or "New game") or "Undo"
        g.setColor(reset and gold or {.16,.26,.25})
        g.rectangle("fill",0,0,c.width,c.height,7)
        text(label,14,(c.width-#label*14)/2,17,reset and dark or (input.match.canUndo and light or muted))
    end}
    return F.column { Info {}, F.row {gap=12,
        Action {id="undo",width=96,height=50}, Action {id="new",width=132,height=50} } }
end
