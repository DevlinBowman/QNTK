-- Drive the detached panel with the public headless graphics fixture.
-- Exercise a real slider, a numeric edit and selection retirement.
local Q = require("qntk")
local F = Q.forma
_G.love = {}
local g = require("tests.support.graphics.surfaces")()
local font = g.newFont(14)
function g.getFont() return font end
function g.setLineWidth() end
local fill = g.rectangle
function g.rectangle(mode,...)
    if mode=="fill" then fill(mode,...) end
end
local Panel = require("inspector.window.panel")
require("inspector.tests.tree")(Panel)
require("inspector.tests.selection")(Panel)
require("inspector.tests.scroll")(Panel)
local Session = require("inspector.host.session")
local motion = require("forma.prefabs.motion")
local ui = F.new()
local cell = F.visual {width=80,height=80,draw=function() end} {}
local owner = ui:mount(F.attach(cell,"drop",motion.rebound {
    impact=motion.squashStretch {},landing=motion.bounce {},
}))
local Preview = require("inspector.host.preview")
local screen,preview = Preview.mount(function()
    return {hit=function() return "selected",owner end,ui=ui,
        layout={match={view={turn=1}}}}
end,{playback=function() end})
local session = Session.new(screen,nil,preview)
local panelResponse
local panel = Panel(768,function(request)
    local view = session:request(request)
    view.serial = request.serial
    panelResponse = view
end)
panel:draw()
panel:receive(session:pick(1,2))
panel:draw()
local function find(id)
    for _,region in ipairs(panel.ui:regions("action")) do
        if region.key==id then return region end
    end
    error("missing "..id)
end

local function click(id,fraction)
    collectgarbage("collect")
    local r = find(id)
    local x,y = r.x+r.width*(fraction or .5),r.y+r.height*.5
    assert(panel.input:press(x,y))
    panel.input:release(x,y)
    if panelResponse then panel:receive(panelResponse); panelResponse=nil end
    panel:draw()
end

assert(panel.status:property("text"):find("Sliders apply"))
click("loop")
assert(panel.view.preview=="waiting" and panel.status:property("text"):find("Trigger"))
click("loop")
assert(panel.view.preview=="idle")
click("pick")
assert(panel.view.picking)
click("pick")
assert(not panel.view.picking)
assert(panel.title:property("text"):find("selected only"))
local function refresh()
    panel:receive({live=session.browser:draw(session,.2)})
    panel:draw()
end
click("tab/runtime")
refresh()
local index
for i,row in ipairs(panel.live.rows) do if row.label=="view" then index=i end end
click("browse:"..index)
refresh()
local value = panel.values[1]
assert(value:property("text")=="1")
screen.layout.match.view.turn=2
refresh()
assert(panel.values[1]==value and value:property("text")=="2")
panel:resize(740,520)
panel:draw()
assert(panel.values[1]:property("text")=="2")
assert(find("history").y<panel.list.root:visible_bounds().y)
click("history")
refresh()
assert(find("browse:"..index).width>600)
click("forward")
refresh()
assert(panel.values[1]:property("text")=="2")
click("back")
refresh()
click("tab/strata")
refresh()
click("tab/trace")
refresh()
panel:resize(448,768)
panel:draw()
click("hits")
assert(panel.view.inspect.hits)
click("hits")
click("tab/motion")
local slider = find("slider:landing.height")
local y = slider.y+slider.height*.5
assert(panel.input:press(slider.x+slider.width*.25,y))
assert(panel.status:property("text")=="Applying…")
local first = panelResponse
panel:receive(first)
panel:draw()
assert(panel.status:property("text"):find("Applied"))
panel.input:move(slider.x+slider.width*.5,y)
assert(panelResponse.serial>first.serial)
panel:receive(panelResponse)
panel:receive(first)
panel:draw()
assert(panel.status:property("text"):find("landing.height = 9",1,true))
panel.input:release(slider.x+slider.width*.5,y)
panel:draw()
panelResponse=nil
assert(owner:behavior("drop"):options().landing:options().height==9)
click("value:landing.height")
panel.input:key("a",true)
panel.input:textinput("12")
assert(panel.status:property("text"):find("Press Return"))
assert(owner:behavior("drop"):options().landing:options().height==9)
panel.input:key("return")
assert(owner:behavior("drop"):options().landing:options().height==12)
panel:receive(panelResponse)
panelResponse=nil
panel:draw()
assert(panel.status:property("text"):find("landing.height = 12",1,true))
click("reset")
assert(owner:behavior("drop"):options().landing:options().height==6)
click("slider:landing.height",.5)
click("reset:landing.height")
assert(owner:behavior("drop"):options().landing:options().height==6)
local stale = session.revision
click("group:landing")
assert(not pcall(find,"slider:landing.height"))
session:pick(1,2)
session:request {op="set",revision=stale,path="landing.height",value=20}
assert(owner:behavior("drop"):options().landing:options().height==6)
ui:unmount()
assert(not session:view().state)
print("Companion panel passed: loop, drag, host confirmation, numeric draft, reset, folding and stale selection")
