-- Prepare only visited highlight masks, independently from a baked floor.
-- The host decides which spots can be targeted, moved to or selected.
local Raster=require("forma.standard.pixels.raster")
local Mask=require("forma.standard.arena.mask")
local function mask(board,spot,pitch,outline)
    local p=Raster.new(math.ceil(board.width/pitch),math.ceil(board.height/pitch))
    local path=Mask.vertices(board,spot,pitch)
    if outline then path=Mask.outline(path,p.width,p.height) end
    p:polygon(path,true,outline)
    return p:runs()
end

return function(F,board,o)
    local cache={}
    local pitch=o.pitch or 1
    assert(pitch>=1 and pitch%1==0,"expected whole-pixel pitch")
    local Highlight=F.visual {
        properties={color=F.color,outline=false,spot=F.property {type="highlight spot",default="",
            check=function(key) return key=="" or board.by_key[key]~=nil end}},
        width=board.width,height=board.height,
        draw=function(c)
            if c.spot=="" or not c.color then return end
            local key=c.spot..tostring(c.outline)
            if not cache[key] then cache[key]=mask(board,board.by_key[c.spot],pitch,c.outline) end
            local ink=c.color
            love.graphics.setColor(ink[1],ink[2],ink[3],ink[4])
            for _,run in ipairs(cache[key]) do
                local x,y=F.pixels.origin(run.x*pitch,run.y*pitch)
                local u,v=F.pixels.origin((run.x+run.w)*pitch,(run.y+1)*pitch)
                love.graphics.rectangle("fill",x,y,u-x,v-y)
            end
        end,
    }
    return Highlight {color=o.color,spot=o.spot,outline=o.outline}
end
