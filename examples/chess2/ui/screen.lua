-- Arrange the chess board and panel in one logical space. QNTK mounts
-- the Forma layout and translates window input into the same coordinates.
local F = require("forma")
local Board = require("ui.coordinates")
local Input = require("ui.input")
local board = require("ui.board")
local panel = require("ui.panel")
local Pieces = require("ui.pieces")
local Pickup = require("ui.pickup")
local text = require("ui.text")

local bounds = {x=0,y=0,w=1000,h=720}

local function body(input)
    local Held = F.visual {
        width=bounds.w,height=bounds.h,
        properties={frame=1,x=0,y=0,angle=0,scale=1,scaleX=1,scaleY=1,pivotX=.5,pivotY=.5},
        draw=function(c,_,_,borrow)
            local id,pose = Pickup.current(input,c)
            if id then Pieces.draw(borrow,input,input.guide.pieces[id],c.frame,pose) end
        end,
    }
    local plane = F.plane(bounds)
    plane:add(bounds,F.row {gap=38,F.part("board",board(input)),panel(input)})
    plane:add(bounds,F.part("held",Held {}))
    return F.with_resources(plane:build(),F.resources {graphics=love.graphics})
end

local function poses(clock)
    return F.frames {clock=clock,count=4,interval=.25,loop=true}
end

return function(match)
    local input = Input.new(match)
    local muted = {.67,.78,.73}
    return {
        width=bounds.w,height=bounds.h,x=44,y=36,
        match=match,input=input,
        body=body(input),
        playback=function(root,_,viewport,playMotion)
            return Pickup.bind(input,root,playMotion,function(piece)
                local _,_,scale = viewport()
                return Pieces.footprint(scale,math.abs(piece.value))
            end)
        end,
        animations={board=poses("motion"),held=poses("pickup")},
        animationRate=function() return input.animations and 1 or 0 end,
        underlay=function()
            text("Art by GCHOC / bz.gamedev",10,678,655,muted,240)
            for file=1,Board.width do
                text(string.char(96+file),16,32+(file-1)*80,652,muted)
            end
            for rank=Board.height,1,-1 do
                text(tostring(rank),16,-30,32+(Board.height-rank)*80,muted)
            end
        end,
    }
end
