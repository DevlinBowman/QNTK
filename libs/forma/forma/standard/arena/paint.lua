-- Rasterize the supplied board once at the artist's chosen pixel pitch.
-- Fill before stroking so shared edges get one final palette index.
local function selected(board,options)
    if not options.cells then return board.spots end
    local result={}
    for i,cell in ipairs(options.cells) do
        result[i]=assert(board:spot(cell.x,cell.y),"unknown overlay spot")
    end
    return result
end

local Mask=require("forma.standard.arena.mask")
local function ink(value,spot,index)
    if type(value)=="function" then return value(spot,index) end
    return value
end

return function(F,board,o)
    local step=o.pitch or 1
    assert(step>=1 and step%1==0,"expected whole-pixel pitch")
    local spots=selected(board,o)
    local function paint(p)
        local paths={}
        for i,s in ipairs(spots) do
            paths[i]=Mask.vertices(board,s,step)
            local color=ink(o.fill,s,i)
            if color then p:polygon(paths[i],color) end
            if o.tile then o.tile(p,s,paths[i],step) end
        end
        for i,s in ipairs(spots) do
            local color=ink(o.border,s,i)
            if color then p:polygon(Mask.outline(paths[i],p.width,p.height),color,true) end
        end
    end
    local Art=F.pixelart {width=math.ceil(board.width/step),height=math.ceil(board.height/step),
        palette=o.palette,draw=paint}
    return Art {pitch=step,width=board.width,height=board.height,opacity=o.opacity}
end
