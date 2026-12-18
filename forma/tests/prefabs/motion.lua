-- Play a return on an inventory token. Compare the public composition
-- with its named parts and exercise independent runs without chess.
local F = require("forma")
local motion = require("forma.prefabs.motion")
local Token = F.visual {
    width=20,height=20,properties={x=0,y=0,angle=0,scale=1,flash=0},draw=function() end,
}

local function composition()
    local ui = F.new()
    local root = ui:mount(F.row {Token {},Token {}})
    local a,b = root:child(1),root:child(2)
    local player = F.player(ui)
    local recipe = motion.rebound {
        approachDuration=.25,duration=.5,turns=-1,
        flight=motion.arc {height=40},landing=motion.bounce {height=3,duration=.25},
    }
    local from = {x=0,y=0,angle=.25,scale=1.1}
    local function bind(target)
        return {target=target,from=from,against={x=0,y=40},to={x=60,y=40}}
    end
    local run = player:play(recipe(bind(a)),{owner=root})
    local p = recipe:parts(bind(b))
    player:play(F.sequence {p.approach,F.parallel {p.flight,p.rotation},p.landing},{owner=root})
    from.y = 1000
    for i=1,8 do
        player:advance(.125)
        for _,field in ipairs({"x","y","scale","angle"}) do
            assert(a:presented(field)==b:presented(field))
        end
        if i==1 then assert(a:presented("y")==10) end
        if i==4 then
            assert(a:presented("x")==30 and math.abs(a:presented("y"))<1e-8)
            assert(a:presented("angle")==-math.pi)
        end
        if i==7 then assert(a:presented("y")==37) end
    end
    assert(run:status()=="finished" and a:presented("angle")==0 and a:presented("scale")==1)
    ui:unmount()
end

local function inventory()
    local ui = F.new()
    local token = ui:mount(Token {x=10,y=2,angle=.25})
    local player = F.player(ui)
    local slot = {x=30,y=50,w=20,h=20}
    local recipe = motion.rebound {
        clock="items",rotation=false,landing=false,
        flight=motion.arc {height=12,marks={arrive=.5}},duration=.5,
    }
    local parts = recipe:parts {target=token,against={x=10,y=60},to=slot}
    local flash = F.tween {property="flash",from=0,to=1,duration=.1}
    local plan = F.parallel {
        F.sequence {parts.approach,parts.flight},
        F.after(parts.flight:mark("arrive"),flash {target=token}),
    }
    local run = player:play(plan,{owner=token})
    player:set_rate("items",0)
    player:advance(2)
    assert(token:presented("y")==2)
    player:set_rate("items",1)
    player:advance(1)
    assert(run:status()=="finished" and token:presented("flash")==1)
    assert(token:presented("x")==40 and token:presented("y")==60)
    assert(token:presented("angle")==.25 and #player:drain()==1)
    run = player:play(plan,{owner=token})
    ui:unmount()
    assert(run:status()=="cancelled")
end

return function()
    composition()
    inventory()
end
