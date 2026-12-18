-- Compose independently retained ground, highlight and actor layers.
-- This sample lets the player relocate the courier to any visible tile.
local Art=require("examples.forma.lantern_court.art")
local Scene={}
Scene.__index=Scene
function Scene.new(F,w,h)
    local board=F.grid.arena {rows=5,columns=6,width=240,height=120,top_width=.75,top_depth=.55}
    local ground=board:paint {palette=Art.day,border="d",tile=Art.tile,
        fill=function(s) return (s.x+s.y)%2==0 and "a" or "b" end}
    local actor=Art.actor(F)
    local layers={
        F.part("ground",F.pixel_bake(ground)),
        F.part("glow",board:highlight {color={1,.80,.38,.32}}),
        F.part("edge",board:highlight {color={1,.85,.43},outline=true}),
        F.part("courier",board:piece {spot="3:3",dy=3,body=F.part("coat",actor{})}),
    }
    local ui=F.new()
    local root=ui:mount(board:view {width=w,height=h,integer=true,layers=layers})
    local pointer=F.pointer(ui,"arena")
    return setmetatable({ui=ui,root=root,pointer=pointer,nav=F.navigation(pointer),
        palettes={F.palette(Art.day),F.palette(Art.night)},time=0},Scene)
end

function Scene:draw()
    self.ui:draw()
    self.pointer:refresh()
end

function Scene:update(dt)
    self.time=(self.time+dt)%2.5
    self.root:part("coat"):set("frame",self.time>2.34 and 2 or 1)
end

function Scene:focus(key,move)
    self.root:part("glow"):set("spot",key or "")
    self.root:part("edge"):set("spot",key or "")
    if move and key then self.root:part("courier"):set("spot",key) end
end

function Scene:point(x,y,move)
    local key,_,b=self.pointer:pick(x,y)
    self.nav:focus(b)
    self:focus(key,move)
end

function Scene:key(key)
    if key=="p" then
        self.night=not self.night
        self.root:part("ground"):set("palette",self.palettes[self.night and 2 or 1])
    elseif key=="return" or key=="space" then self:focus(self.nav:activate(),true)
    elseif key=="left" or key=="right" or key=="up" or key=="down" then
        local id=self.nav:move(key)
        self:focus(id)
    end
end
return Scene
