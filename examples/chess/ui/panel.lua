-- Show the active player's turn, move pairs and promotion controls. This
-- panel reads the same public view as the squares.
local F = require("forma")
local B = require("rules.board")
local inspect = require("ui.inspect")
local markers = require("ui.markers")
local g = love.graphics
local light, muted, gold = {1,.96,.85}, {.65,.76,.72}, {1,.79,.4}
local dark = {.066,.14,.145}
local fonts = {}
local function text(value,size,x,y,color)
    fonts[size] = fonts[size] or g.newFont(size)
    g.setFont(fonts[size])
    g.setColor(color)
    g.print(value,x,y)
end

local function status(input)
    local match = input.match
    local view = match.view
    local side = view.turn==1 and "White" or "Black"
    local title = match.result or (side.." to move")
    local white = view.turn==1
    local backdrop = white and light or {.035,.084,.09}
    local ink = white and dark or light
    g.setColor(view.check and markers.coral or muted)
    g.rectangle("fill",0,85,240,54,9)
    g.setColor(match.result and gold or backdrop)
    g.rectangle("fill",2,87,236,50,7)
    if match.result then
        text(title,23,13,97,dark)
    else
        g.setColor(ink)
        g.circle("fill",25,112,12)
        g.setColor(backdrop)
        g.circle("fill",25,112,9)
        text(title,25,48,96,ink)
    end
    local total = #match.routes
    local hint = total..(total==1 and " legal move" or " legal moves")
    if match.result=="Checkmate" then hint = view.turn==1 and "Black wins" or "White wins"
    elseif match.result then hint = "Game drawn"
    elseif input.promotion then hint = "Promote to"
    elseif view.check then hint = "In check  ·  "..hint end
    text(hint,16,0,148,view.check and markers.coral or gold)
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
        text(guide.mobile.." can move",13,25,183,light)
        markers.draw("blocked",121,192)
        text(guide.blocked.." blocked",13,134,183,light)
        switch(input,region,"mobility",192)
    end
    markers.draw("danger",10,222)
    text(guide.attacked.." attacked",14,25,213,light)
    switch(input,region,"danger",222)
end

local function inspector(input)
    local title,detail,attacks,danger = inspect(input)
    text(title,19,0,259,light)
    text(detail,15,0,288,muted)
    if attacks then text(attacks,15,0,311,danger and markers.coral or muted) end
end

local function notation(move)
    local suffix = move.movement and " "..move.movement or ({[2]="N",[3]="B",[4]="R",[5]="Q"})[move.promotion] or ""
    return B.name(move.from).." – "..B.name(move.to)..suffix
end

local function history(moves)
    text("RECENT MOVES",13,0,364,muted)
    if #moves==0 then return text("No moves yet",16,0,399,muted) end
    local first = math.max(1,math.ceil(#moves/2)-3)
    for i=first*2-1,#moves do
        local row = math.ceil(i/2)
        local y = 397+(row-first)*32
        if i%2==1 then text(tostring(row)..".",15,0,y,muted) end
        text(notation(moves[i]),17,i%2==1 and 41 or 145,y,i==#moves and gold or light)
    end
end

local function header(input,region)
    text("Q N T K    /    L O C A L   P L A Y",12,0,2,gold)
    text("Chess",44,0,26,light)
    g.setColor(.23,.34,.32)
    g.rectangle("fill",0,346,240,1)
    g.rectangle("fill",0,245,240,1)
    status(input)
    if input.promotion then
        for i,label in ipairs({"Q","R","B","N"}) do
            local x = (i-1)*62
            g.setColor(gold)
            g.rectangle("fill",x,183,54,41,6)
            text(label,20,x+19,191,dark)
            region(tostring(6-i),x,183,54,41,"action")
        end
    else
        overlays(input,region)
    end
    inspector(input)
    history(input.match.view.moves)
    if input.error then text("Save failed · "..input.error,14,0,543,gold)
    elseif input.confirm then text("Replace this game?",15,0,543,gold)
    elseif #input.match.view.moves>0 then text("Saved locally",14,0,543,muted) end
end

return function(input)
    local Info = F.visual { width=240,height=590,draw=function(_,region) header(input,region) end }
    local Action = F.button {draw=function(c)
        local reset = c.id=="new"
        local label = reset and (input.confirm and "Confirm" or "New game") or "Undo"
        g.setColor(reset and gold or {.16,.26,.25})
        g.rectangle("fill",0,0,c.width,c.height,7)
        text(label,16,reset and 26 or 27,15,reset and dark or (input.match.canUndo and light or muted))
    end}
    return F.column { Info {}, F.row {gap=12,
        Action {id="undo",width=96,height=50}, Action {id="new",width=132,height=50} } }
end
