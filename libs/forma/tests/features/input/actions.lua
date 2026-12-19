-- Drive a two-step picker through the public screen and event APIs.
-- Replacing its items between press and release invalidates the gesture.
local F = require("forma")
local function picker()
    local items = {{"a","b","red"},{"a","b","blue"},{"b","a"}}
    local publication,activated = {},nil
    local function current() return publication end
    local selection = F.selection {
        publication=current,items=function() return items end,
        locate=function(item) return item[1],item[2],item[3] end,
        preview=function(item) return item[3] end,
        activate=function(item) activated=item return true end,
    }
    local input = F.selectionInput(selection,{},nil,{
        reset={confirm=true,run=function() activated=nil return true end},
    })
    assert(selection:count("a")==2 and selection:grab("a") and selection:canDrop("b"))
    assert(input:activate("b") and input:scope().blue and input:home()=="red")
    input:point("blue")
    assert(input.preview.view=="blue" and input:activate("blue") and activated==items[2])
    input:clear()
    input:activate("reset")
    assert(input:scope().reset and input:activate("reset") and not activated)
    input:clear()
    return input,current,function() publication={} end,function() return activated end
end

local function paths()
    local items = {{"solo"},{"team","member","role","day"},{"team","member","role","night"}}
    local selected
    local picker = F.selection {
        publication=function() return items end,items=function() return items end,
        locate=function(item) return item end,
        activate=function(item) selected=item return true end,
    }
    assert(not picker:grab("solo") and picker:activate("solo") and selected==items[1])
    assert(picker:activate("team") and picker:activate("member"))
    assert(picker.order[1]=="role" and picker:activate("role"))
    assert(picker.order[2]=="night" and picker.choices.day==items[2])
    assert(picker:activate("night") and selected==items[3])
    items = {{"prefix"},{"prefix","ambiguous"}}
    assert(not pcall(picker.sync,picker))
    items = {{[1]="a",[3]="gap"}}
    assert(not pcall(picker.sync,picker))
end

local function alternatives()
    local items = {{"a","b",1,3},{"a","b",1,4},{"a","b",2,3},{"a","c",2,3},{"a","c",2,4}}
    local selected
    local selection = F.selection {
        publication=function() return items end,items=function() return items end,
        locate=function(item) return item[1],item[2],item[3],item[4] end,
        activate=function(item) selected=item return true end,
    }
    local input = F.selectionInput(selection,{})
    assert(input:activate("a") and input:activate("b") and input:scope()[2])
    assert(input:activate(1) and not selected and input:home()==3)
    assert(input:activate(4) and selected==items[2])
    input:clear()
    assert(input:activate("a") and input:activate("b") and input:activate(2))
    assert(selected==items[3])
    input:clear()
    assert(input:activate("a") and input:activate("c") and input:home()==3)
    assert(input:activate(4) and selected==items[5])
end

local function overlap()
    local ui = F.new()
    local face = F.visual {width=40,height=20,draw=function(_,region)
        region("base",0,0,40,20,"action")
        region("top",10,0,20,20,"action")
    end}
    local selected, disabled
    local router = F.actionRouter(ui,{
        home=function() return "base" end,
        enabled=function(_,key) return key~=disabled end,
        activate=function(_,key) selected=key end,
    })
    ui:mount(face{})
    ui:draw()
    router:present()
    router:press("keyboard","keyboard","return")
    router:release("keyboard","return")
    assert(selected=="base","keyboard must address the focused region")
    selected=nil
    router:press("gamepad","pad","x")
    router:release("pad","x")
    assert(selected=="base","gamepad must address the focused region")
    selected=nil
    router:press("keyboard","keyboard","return")
    disabled="base"
    router:release("keyboard","return")
    assert(not selected)
    router:pointer("mouse","mouse",1,"press",20,10)
    router:pointer("mouse","mouse",1,"release",20,10)
    assert(selected=="top","pointer must address the topmost region")
    router:close()
end

return function()
    alternatives()
    paths()
    local input,current,replace,activated = picker()
    local g = require("tests.support.graphics.recorder")()
    function g.getDimensions() return 100,40 end
    love = {graphics=g}
    overlap()
    local button = F.button {}:extend {width=20,height=20}
    local focused
    local profile = {indicator={draw=function(region) focused=region.key end}}
    local screen = F.screen({
        width=40,height=20,input=input,body=F.row {button{id="a"},button{id="b"}},
    },profile,current)
    F.bindEvents(love,function() return screen end)
    screen:draw()
    love.keypressed("right")
    love.keyreleased("right")
    screen:draw()
    assert(focused=="a")
    love.mousepressed(70,20,1)
    replace()
    love.mousereleased(70,20,1)
    assert(not input.selection.selected and not activated())
    screen:draw()
    love.touchpressed(1,70,20)
    love.touchreleased(1,70,20)
    assert(input.selection.selected=="b")
    screen:press(30,20)
    assert(activated()[1]=="b")
    screen:close()
end
