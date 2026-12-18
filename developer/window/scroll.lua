-- Back a single Forma scrollbar with a bounded range of inspector rows.
-- Prefetch nearby rows without taking over the scroll gesture or the tree.
local F = require("forma")
local Scroll = {pitch=46}

function Scroll.populate(page,build)
    local live,list = page.live,page.list
    local pitch = live.capacity and Scroll.pitch or 0
    list.root:set("extent",live.total*pitch)
    list.root:set("origin",live.offset*pitch)
    page.generation = (page.generation or 0)+1
    local function key(_,i) return page.generation.."/"..i end
    F.window(list.root:child(1),live.rows,1,#live.rows,key,build)
    page.revealed,page.requested,page.hover = nil,nil,nil
end

local function desiredRange(live,view,offset)
    local first,last = F.grid.range(live.total,1,Scroll.pitch,view,offset)
    local margin = math.max(0,math.floor((live.capacity-(last-first+1))/4))
    local head,tail = live.offset,live.offset+#live.rows
    if (head==0 or first>head+margin) and (tail==live.total or last<=tail-margin) then return end
    local start = math.floor((first+last-1-live.capacity)/2)
    return math.max(0,math.min(start,live.total-live.capacity))
end

function Scroll.follow(page)
    local live = page.live
    if not live or not live.capacity or live.hot then return end
    local root = page.list.root
    local start = desiredRange(live,root:measurement().view,root:property("offset"))
    if not start or start==live.offset or start==page.requested then return end
    page.requested = start
    page.transmit {op="scroll",epoch=live.epoch,revision=page.view.revision,path=start}
end

return Scroll
