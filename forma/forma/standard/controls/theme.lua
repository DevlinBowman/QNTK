-- Match the bundled meter by default. A kit can replace the whole face
-- or specialize a single control without changing event dispatch.
local function fill(g,ink,x,y,w,h)
    g.setColor(ink[1],ink[2],ink[3],ink[4] or 1)
    g.rectangle("fill",x,y,w,h)
end

local function defaultPainter(base,active,hot,ink)
    return function(c,kind)
        local g=love.graphics
        local highlight=c.hovered or c.focused or c.pressed
        fill(g,highlight and hot or base,0,0,c.width,c.height)
        if kind=="slider" then
            local y=c.height/2
            fill(g,active,0,y-2,c.width*c.fraction,4)
            fill(g,ink,math.max(0,(c.width-6)*c.fraction),y-7,6,14)
        elseif kind=="checkbox" or kind=="radio" then
            fill(g,ink,6,c.height/2-6,12,12)
            fill(g,c.selected and active or base,8,c.height/2-4,8,8)
        elseif kind=="toggle" then
            fill(g,c.selected and active or hot,5,c.height/2-6,26,12)
            fill(g,ink,c.selected and 20 or 6,c.height/2-5,10,10)
        elseif c.selected then
            fill(g,active,0,c.height-3,c.width,3)
        end
        if c.disabled then fill(g,{0,0,0,.5},0,0,c.width,c.height) end
    end
end

return function(F,spec)
    local base=spec.background or {.15,.15,.15}
    local active=spec.accent or {.3,.8,.4}
    local hot=spec.hover or {.28,.28,.28}
    local ink=spec.color or {1,1,1}
    local paint=defaultPainter(base,active,hot,ink)
    local function face(kind,options)
        local inset=kind=="toggle" and 36 or (kind=="checkbox" or kind=="radio") and 24 or 6
        local painter=options.draw or spec.draw or paint
        return F.button {
            properties={fraction=0},
            draw=function(c,plan,resources) painter(c,kind,resources,F.button_state(c)) end,
            measure=function(m)
                if m.count==0 then return m.width or 120,m.height or 28 end
                local w,h=m:measure(1,math.max(0,m.max_width-inset-4))
                return m.width or w+inset+4,m.height or math.max(28,h+4)
            end,
            arrange=function(a)
                a:clip()
                if a.count>0 then
                    local _,h=a:size(1)
                    a:place(1,inset,(a.height-h)/2)
                end
            end,
        }
    end
    return {
        face=face,font=spec.font,accent=active,base=base,ink=ink,
        label=function(text,options)
            return F.text {text=text or "",font=options.font or spec.font or love.graphics.getFont(),
                fit=options.fit or spec.fit,color=options.color or ink,wrap="none",overflow="ellipsis"}
        end,
    }
end
