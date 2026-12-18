-- Check the boundaries between motion phases, input samples and sparse
-- artwork. Each probe exercises the public opt-in API in isolation.
local F = require("forma")
local M = require("forma.prefabs.motion")
local V = require("forma.prefabs.visual")
local start,finish = {x=0,y=0},{x=20,y=20}

local function composition()
    local mix = M.mix {M.spin {turns=.5}}
    local calls = 0
    local clip = mix:clip {options={
        ease=M.ease.quadIn,channels={angle="heading"},
        map=function() calls = calls+1 end,
    }}
    calls = 0
    local sample = clip:preview(.5)
    assert(calls==1 and sample.heading==math.pi*.25)
    local fall = M.mix {M.fall {},from=start,to=finish}
    assert(fall:preview(.5).y==5)
    assert(M.spin {turns=11}:preview(1).angle==0)
    assert(M.lean {}:preview(1,{from=start,to={x=0,y=2}}).angle==0)
    assert(M.lookAt {angle=.6}:preview(1,{from=start,to=start}).angle==.6)
end

local function phases()
    local ui = F.new()
    local Token = F.visual {width=10,height=10,properties={x=0,y=0,angle=0},draw=function() end}
    local token = ui:mount(Token {})
    local player = F.player(ui)
    local use = {target=token,from=start,against={x=0,y=20},to=finish}
    local rebound = M.rebound {
        approach=M.fall {duration=0},flight=M.mix {M.arc {},clock="air",duration=.4},
        peak=4,landing=false,
    }
    player:set_rate("air",0)
    local run = player:play(rebound(use),{owner=token})
    player:advance(.15)
    assert(token:presented("angle")==0 and token:presented("x")==0)
    player:set_rate("air",1)
    player:advance(.2)
    assert(math.abs(token:presented("angle")-math.pi)<1e-8 and token:presented("y")==4)
    run:cancel()
    local leap = M.leap {anticipation=false,landing=M.bounce {}}
    player:play(leap(use),{owner=token})
    player:advance(.7)
    assert(token:presented("x")==finish.x and token:presented("y")==finish.y)
    ui:unmount()
end

local function grab()
    local pose,state = {startX=0,startY=0,x=12,y=0},{}
    M.magnetism {anchor=function() return nil end}(pose,{},{})
    assert(pose.x==12)
    local measure = M.velocity {response=10}
    measure(pose,{dx=12,dy=-5,dt=0},state)
    assert(pose.velocity.x==120 and pose.velocity.y==-50)
    measure(pose,{dx=0,dy=0,dt=0},state)
    assert(pose.velocity.x==120)
    measure(pose,{dx=0,dy=0,dt=.1},state)
    assert(math.abs(pose.velocity.x-120*math.exp(-1))<1e-8)
end

local function bindings()
    local pivot = {u=.2,v=.3}
    local clip = M.sway {pivot=M.input("pivot")}:clip {inputs={pivot=pivot}}
    pivot.u = .9
    assert(clip:preview(.4).pivotX==.2)
    assert(not pcall(function() M.hitstop {speed=math.huge} {} end))
    assert(not pcall(function() M.squash {amount=1}:clip() end))
    local squash = M.squashStretch {amount=M.input("amount")}
    assert(not pcall(function() squash:clip {inputs={amount=1}} end))
    assert(not pcall(function() squash:clip {inputs={amount=.2},options={pause=.8}} end))
    assert(M.stretch {amount=1}:preview(.5).scaleY==2)
end

local function sparse()
    local c = {x=0,y=0,ink={1,0,0},pixels={{x=0,y=0}},history={{x=-5,y=0}}}
    for _,name in ipairs({"ghost","trail","afterimage"}) do
        local count = 0
        local function plot(_,_,ink)
            assert(ink==c.ink)
            count = count+1
        end
        local effect = V[name] {}
        effect:emit(.1,c,plot)
        assert(count>0,name)
        count = 0
        effect:emit(1,c,plot)
        assert(count==0,name)
    end
    local count = 0
    V.smear {}:emit(0,c,function() count = count+1 end)
    assert(count==1)
    assert(not pcall(function() V.ghost {stride=0}:emit(.2,c,function() end) end))
    assert(not pcall(function() V.spark {count=1.5}:emit(.2,c,function() end) end))
end

return function()
    composition()
    phases()
    grab()
    bindings()
    sparse()
end
