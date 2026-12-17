-- Anchor independently mounted pieces at a center, edge or custom offset.
-- Moving a piece changes only placement and preserves its playback visit.
local function pose(board,item,key)
    local spot=assert(board.by_key[key],"missing piece location")
    local x,y=board:anchor(spot.x,spot.y,item.edge)
    local scale=(item.scale or 1)*(item.perspective and spot.visual_scale or 1)
    return x+(item.dx or 0)*scale,y+(item.dy or 0)*scale,scale
end

local function place(a,index,board,item,key)
    local x,y,s=pose(board,item,key)
    local w,h=a:size(index)
    a:place(index,x-w*(item.anchor_x or .5)*s,y-h*(item.anchor_y or 1)*s,s,s)
end

return function(F,board,items,single)
    local children,slots={},{}
    for i,item in ipairs(items) do
        local key=item.spot or assert(board:spot(item.x,item.y),"missing piece location").key
        slots[i]={key=key,edge=item.edge,scale=item.scale,perspective=item.perspective,
            anchor_x=item.anchor_x,anchor_y=item.anchor_y,dx=item.dx,dy=item.dy}
        children[i]=assert(item.body,"missing piece body")
    end
    local properties={}
    if single then
        properties.spot=F.property {type="arena spot",default=slots[1].key,
            check=function(key) return board.by_key[key]~=nil end}
    end
    local Layout=F.layout {
        properties=properties,
        measure=function(m)
            for i=1,m.count do m:measure(i,"intrinsic","intrinsic") end
            return board.width,board.height
        end,
        arrange=function(a)
            for i,slot in ipairs(slots) do
                place(a,i,board,slot,single and a.props.spot or slot.key)
            end
        end,
    }
    return Layout {children=children}
end
