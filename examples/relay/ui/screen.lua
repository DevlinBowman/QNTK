-- Draw the two public stations beside the current participant's actions.
-- Forma owns hit regions and navigation across both presentations.
local F = require("forma")
local Input = require("ui.input")
local g = love.graphics
local light,muted,gold = {1,.96,.85},{.65,.76,.72},{1,.79,.4}
local dark,mint = {.066,.14,.145},{.38,.85,.71}

local function text(x,y,message,color)
    g.setColor(color or light)
    g.print(message,x,y)
end

local function stations(m,preview)
    text(32,36,"RELAY    /    "..(m.result or "Player "..m.seat),gold)
    for id,station in ipairs((preview or m.view).board) do
        local y = 100+(id-1)*94
        text(32,y,"PLAYER "..id,id==m.seat and mint or muted)
        text(32,y+26,("Core  %d     Escort  %d     Energy  %d"):format(station.core,station.escort,station.energy))
    end
    text(32,298,"Your shields    "..m.view.reserve,muted)
    local hits = m.view.hits
    for i=math.max(1,#hits-3),#hits do
        local hit = hits[i]
        local message = ("P%d   ›   %s     %d of %d damage"):format(hit.side,hit.target,hit.applied,hit.cost)
        text(32,452-(#hits-i)*26,message,hit.remaining==0 and gold or muted)
    end
end

local function actions(input,region)
    local incoming = input.match.view.incoming
    local heading = incoming and ("Defend "..incoming.target.." against "..incoming.cost) or "Actions"
    text(332,36,heading,gold)
    for index,item in ipairs(input:items()) do
        local y = 30+index*47
        g.setColor(item.key=="mode" and muted or mint)
        g.rectangle("fill",332,y,274,38,7)
        text(348,y+12,item.text,dark)
        region(item.key,332,y,274,38,"action")
    end
    if input.issue then text(332,468,tostring(input.issue),gold)
    elseif input.preview then text(332,468,"Preview",muted) end
end

return function(match)
    local input = Input.new(match)
    local Panel = F.visual {width=640,height=500,draw=function(_,region)
        stations(match,input.preview)
        actions(input,region)
    end}
    return {width=640,height=500,match=match,input=input,body=Panel {}}
end
