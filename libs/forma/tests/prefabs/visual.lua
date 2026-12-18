-- Verify repeatable palette-exact samples and player progress with
-- both sparse sprites and procedural particles.
local F = require("forma")
local V = require("forma.prefabs.visual")
local red,blue = {1,0,0},{0,0,1}
local context = {
    x=12,y=18,ink=red,pixels={{x=0,y=0,ink=red},{x=4,y=4,ink=blue}},
    history={{x=2,y=0},{x=4,y=1},{x=7,y=12},{x=8,y=14}},
}
local names = [[flash blink afterimage trail smear impactLines dustPuff spark
    shockwave shadowSeparation silhouette pixelScatter ghost]]

local function samples(effect,t)
    local out = {}
    effect:emit(t,context,function(x,y,ink,grid)
        assert(grid==2 and x%grid==0 and y%grid==0)
        assert(ink==red or ink==blue)
        out[#out+1] = x..","..y..(ink==red and "r" or "b")
    end)
    return table.concat(out," ")
end

return function()
    for name in names:gmatch("%S+") do
        local make = V[name]
        local recipe = make {grid=2,speed=2}
        local ui = F.new()
        local Face = F.visual {width=40,height=40,properties={[name]=0},draw=function() end}
        local target = ui:mount(Face {})
        local player = F.player(ui)
        local run = player:play(recipe {target=target},{owner=target})
        player:advance(recipe:options().duration/16)
        local t = target:presented(name)
        assert(math.abs(t-.125)<1e-6)
        local frame = samples(recipe,t)
        assert(#frame>0 and samples(recipe,t)==frame,name)
        player:advance(1)
        assert(run:status()=="finished" and target:presented(name)==1)
        ui:unmount()
    end
    local dust = V.dustPuff {count=V.input("size")}:bind {inputs={size=4}}
    assert(dust:options().count==4)
end
