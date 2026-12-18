-- Exercise every published motion with real player leases or per-grab
-- state. These probes are independent of the chess implementation.
local F = require("forma")
local M = require("forma.prefabs.motion")

local function track(name,make)
    local use = {from={x=0,y=10},to={x=35,y=46},around={x=9,y=20}}
    local recipe,fast = make {},make {speed=2}
    local props,changed = recipe:preview(0,use),false
    local normal,quick = recipe:clip(use),fast:clip(use)
    for i=1,32 do
        local p,q = normal:preview(i/32),quick:preview(i/32)
        for k,v in pairs(p) do
            assert(math.abs(v)<math.huge and v==q[k],name.." changed its path")
            if math.abs(props[k]-v)>1e-5 then changed = true end
        end
    end
    assert(changed,"stationary "..name)
    local ui = F.new()
    local Body = F.visual {properties=props,width=60,height=40,draw=function() end}
    local target = ui:mount(Body {})
    use.target = target
    local player = F.player(ui)
    local run = player:play(fast(use),{owner=target})
    player:advance(make:parameters().duration*.25)
    for k,v in pairs(normal:preview(.5)) do
        assert(math.abs(target:presented(k)-v)<1e-7,name)
    end
    player:advance(10)
    assert(run:status()=="finished")
    ui:unmount()
end

local function grab(name,make)
    local effect = make(name=='tether' and {length=10} or {})
    local sample = {dx=18,dy=-20,dt=.05,elapsed=.05,u=.25,v=.4}
    local function start()
        local p = {x=28,y=20,startX=10,startY=40,u=.25,v=.4,angle=0,scale=1}
        effect(p,sample,{})
        return p
    end
    local p,q = start(),start()
    assert(p.x==q.x and p.y==q.y and p.angle==q.angle and p.scale==q.scale,name)
    assert(p.x~=28 or p.y~=20 or p.angle~=0 or p.scale~=1 or p.velocity,name)
end

local function groups()
    local ui = F.new()
    local Body = F.visual {width=10,height=10,draw=function() end,
        properties={x=0,y=0,offset_x=0,offset_y=0,scaleX=1,scaleY=1,pivotX=0,pivotY=0}}
    local target = ui:mount(Body {})
    local player = F.player(ui)
    local leap = M.leap {} {target=target,to={x=42,y=64}}
    local run = player:play(F.sequence {M.hitstop {duration=.1} {},leap},{owner=target})
    player:advance(.05)
    assert(target:presented("offset_y")==0)
    player:advance(.1)
    assert(target:presented("offset_y")>0)
    player:advance(2)
    assert(run:status()=="finished" and target:presented("x")==42)
    ui:unmount()
end

local function scripts()
    local fall = M.fall {duration=.24,speed=M.input("tempo",2)}
    assert(fall:adjustments().speed==nil)
    local normal = M.fall {}
    local quick = normal:adjust {speed=2}
    assert(quick:adjustments().speed.value==2 and normal:options().speed==1)
    assert(not pcall(function() normal:adjust {speed=0} end))
    local start = {from={x=0,y=0},to={x=0,y=80}}
    assert(fall:preview(.5,start).y==20)
    assert(fall:extend {ease=M.ease.linear}:preview(.5,start).y==40)
    local setup = M.define({duration=.5,amount=3},function(s)
        return function(t) return {energy=t*s.amount} end
    end)
    local custom = setup {amount=M.input("strength")}
    assert(custom:preview(.5,{inputs={strength=10}}).energy==5)
    assert(not pcall(function() custom:preview(.5) end))
    assert(not pcall(function() M.pop {speed=0}:clip() end))
    local mix = M.mix {M.pop {},M.pop {},M.shake {}}
    assert(mix:preview(.32).scale==M.pop {}:preview(.32).scale^2)
    local p = M.squashStretch {volume=1,pivot={u=.5,v=1}}:preview(.3)
    assert(math.abs(p.scaleX*p.scaleY-1)<1e-7)
    local x,y = M.transform(p,16,16,8,16)
    assert(x==8 and y==16)
end

return function()
    local special = {rebound=true,leap=true,hitstop=true,mix=true}
    local count = 0
    for name,make in pairs(M) do
        if type(make)=="table" and make.parameters and not special[name] then
            if type(make {})=="function" then grab(name,make) else track(name,make) end
            count = count+1
        end
    end
    assert(count==73,count)
    groups()
    scripts()
end
