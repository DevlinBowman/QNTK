-- Freeze authored pixel runs once and let mounted icons switch palettes
-- or frames independently. No image file or shared graphics state is needed.
local Raster=require("forma.standard.pixels.raster")
local Grid=require("forma.geometry.pixels")
local Fit=require("forma.standard.assets.fit")
local Content=require("forma.standard.text.content")
local function compile(spec)
    local rows=spec.rows
    local width=spec.width or (rows and #rows[1])
    local height=spec.height or (rows and #rows)
    local brush=Raster.new(width,height)
    if rows then
        for _,line in ipairs(rows) do assert(#line==width,"inconsistent pixel row width") end
        assert(#rows==height,"inconsistent pixel row count")
        brush:stamp(rows,0,0,spec.empty)
    end
    if spec.draw then spec.draw(brush) end
    return {width=width,height=height,runs=brush:runs()}
end

local function draw(c,frame,colors)
    local g=love.graphics
    local x,y,s=Fit.rect("contain",frame.width,frame.height,c.width,c.height,c.anchor_x,c.anchor_y,true,g)
    local last
    for _,run in ipairs(frame.runs) do
        if last~=run.ink then
            local color=colors[run.ink]
            g.setColor(color[1],color[2],color[3],color[4]*c.opacity)
            last=run.ink
        end
        local u=c.flip_x and frame.width-run.x-run.w or run.x
        local v=c.flip_y and frame.height-run.y-1 or run.y
        if c.pitch>0 then
            local left,top=Grid.origin(u*c.pitch,v*c.pitch,g)
            local right,bottom=Grid.origin(math.min(c.width,(u+run.w)*c.pitch),math.min(c.height,(v+1)*c.pitch),g)
            if right>left and bottom>top then g.rectangle("fill",left,top,right-left,bottom-top) end
        else
            g.rectangle("fill",x+u*s,y+v*s,run.w*s,s)
        end
    end
end

return function(F)
    local seal,read=F.record("pixel palette")
    function F.palette(colors)
        local palette={}
        for ink,rgba in pairs(colors) do
            assert(Content.color(rgba),"invalid color for "..tostring(ink))
            palette[ink]={rgba[1],rgba[2],rgba[3],rgba[4] or 1}
        end
        return seal(palette)
    end
    function F.pixelart(spec)
        local frames={}
        for i,frame in ipairs(spec.frames or {spec}) do
            frames[i]=compile(frame)
            assert(frames[i].width==frames[1].width and frames[i].height==frames[1].height,
                "animation requires a stable source canvas")
        end
        local function covers(value)
            local colors=read(value)
            if not colors then return false end
            for _,frame in ipairs(frames) do
                for _,run in ipairs(frame.runs) do if not colors[run.ink] then return false end end
            end
            return true
        end
        local unit=F.number {default=.5,min=0,max=1}
        local palette=read(spec.palette) and spec.palette or F.palette(spec.palette)
        return F.visual {
            properties={ palette=F.property {type="complete pixel palette",default=palette,check=covers},
                frame=F.property {type="pixel frame",default=1,check=function(i)
                    return type(i)=="number" and frames[i]~=nil
                end},
                pitch=F.number {default=0,min=0},flip_x=false,flip_y=false,anchor_x=unit,anchor_y=unit,
                opacity=F.number {default=1,min=0,max=1} },
            measure=function() return frames[1].width,frames[1].height end,
            draw=function(c) draw(c,frames[c.frame],read(c.palette)) end,
        }
    end
end
