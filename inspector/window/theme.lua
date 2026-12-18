-- Give the companion one visual language for actions, branches and
-- read-only data while keeping Forma's input and selection behavior.
local T = {
    canvas={.063,.086,.114}, surface={.105,.14,.178}, edge={.18,.235,.282},
    ink={.92,.95,.975}, muted={.67,.75,.82}, faint={.43,.52,.61},
    mint={.49,.91,.78}, wash={.105,.26,.255}, hot={.155,.235,.283},
    blue={.52,.77,1}, gold={1,.76,.44}, violet={.78,.69,1},
}

function T.fill(color,x,y,w,h,r)
    local g=love.graphics
    g.setColor(color[1],color[2],color[3],1)
    g.rectangle("fill",x,y,w,h,r or 0,r or 0)
end

local function hot(c)
    return c.hovered or c.pressed or c.focused
end

function T.action(c)
    if c.disabled then return end
    T.fill(c.selected and T.wash or hot(c) and T.hot or T.surface,0,0,c.width,c.height,6)
    if c.selected then T.fill(T.mint,8,c.height-3,c.width-16,2,1) end
end

function T.tab(c)
    if hot(c) or c.selected then
        T.fill(c.selected and T.wash or T.surface,0,0,c.width,c.height,5)
    end
    T.fill(c.selected and T.mint or T.edge,0,c.height-2,c.width,c.selected and 2 or 1)
end

function T.branch(current)
    return function(c)
        if current or c.selected or hot(c) then
            T.fill(c.selected and T.wash or hot(c) and T.hot or T.surface,0,1,c.width,c.height-2,5)
        end
        for i=0,3 do T.fill(current and T.mint or T.muted,7+i,12+i,8-i*2,1) end
        if current or c.selected then
            T.fill(T.mint,0,4,3,c.height-8,1)
        end
    end
end

function T.row(c)
    if c.selected or hot(c) then
        T.fill(c.selected and T.wash or T.hot,0,1,c.width,c.height-2,4)
    else
        T.fill(T.surface,0,1,c.width,c.height-2,4)
    end
    if c.selected then T.fill(T.mint,0,4,3,c.height-8,1) end
end

local kinds = {fact=T.mint,write=T.gold,begin=T.blue,finish=T.violet}
function T.kind(kind)
    return kinds[kind] or T.ink
end

return T
