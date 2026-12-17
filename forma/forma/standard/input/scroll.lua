-- Resolve scroll limits and thumb geometry from the measured child.
-- The reserved gutter remains outside content and its hit regions.
local function clamp(value,limit) return math.max(0,math.min(value,limit)) end

local function measure(m)
    assert(m.count==1,"scroll requires one body")
    local vertical = m.props.axis == "vertical"
    local w,h = m.width or m.max_width,m.height or m.max_height
    assert(w < math.huge and h < math.huge,"scroll requires finite width and height")
    local bar = m.props.scrollbar
    local space = bar == "none" and 0 or math.min(m.props.thickness,vertical and w or h)
    local view = vertical and h or w
    local x,y = vertical and w or "intrinsic",vertical and "intrinsic" or h
    if bar=="auto" then
        local tw,th = m:trial(1,x,y)
        if math.max(m.props.extent,vertical and th or tw)<=view then space=0 end
    end
    local cw,ch = m:measure(1,vertical and w-space or x,vertical and y or h-space)
    local length = math.max(m.props.extent,vertical and ch or cw)
    local limit = math.max(0,length-view)
    local thumb = math.min(view,math.max(12,view*view/math.max(1,length)))
    return w,h,{vertical=vertical,view=view,limit=limit,thumb=thumb,gutter=space}
end

local function position(p,offset)
    return p.limit>0 and clamp(offset,p.limit)*(p.view-p.thumb)/p.limit or 0
end

local function draw(c,region,p)
    if c.id~="" then region(c.id,0,0,c.width,c.height,"scroll") end
    if p.gutter==0 then return end
    local x,y = position(p,c.offset),c.height-p.gutter
    local w,h = p.thumb,p.gutter
    if p.vertical then x,y,w,h=c.width-p.gutter,x,h,w end
    local ink = c.tint or {.65,.65,.65,.85}
    love.graphics.setColor(ink[1],ink[2],ink[3],ink[4])
    love.graphics.rectangle("fill",x,y,w,h)
    if c.id~="" then region(c.id,x,y,w,h,"scrollbar") end
end

return function(F)
    F.scroll=F.layout {
        properties={ axis="vertical", scrollbar="auto", offset=0, extent=0, origin=0,
            id="", tint=F.color, thickness=F.number {default=8,min=0} },
        measure=measure, draw=draw,
        arrange=function(a,p)
            local delta=a.props.origin-clamp(a.props.offset,p.limit)
            a:clip()
            a:place(1,p.vertical and 0 or delta,p.vertical and delta or 0)
        end,
    }
end
