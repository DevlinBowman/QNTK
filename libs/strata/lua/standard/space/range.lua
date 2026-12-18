-- Measure against the declared grid metric. Small fixed projections visit
-- indexed coordinates and preserve identity order without scanning the board.
local a=require("lua.author")
local M={}

function M.within(zone,origin,target,radius)
    return a.between(zone.distance(origin,target),0,radius)
end

function M.range(zone,origin,radius,options)
    local cells=options and options.cells
    if type(radius)=="number" then
        assert(radius>=0 and radius%1==0,"invalid range")
    end
    if radius==1 then
        local neighbors=require("lua.standard.space.neighbors")
        return neighbors(zone,origin,{members=not cells,center=true,order="identity"})
    end
    if type(radius)~="number" or radius>3 then
        local pool=cells and zone.cells() or zone.members()
        return a.filter(pool,"range.item",M.within(zone,origin,a.var("range.item"),radius))
    end
    local lookup=cells and zone.offsetCells or zone.offsetMembers
    local items=a.empty()
    for dx=-radius,radius do
        local height=zone.adjacency=="diagonal" and radius or radius-math.abs(dx)
        for dy=-height,height do
            items=a.merge_ids(items,lookup(origin,dx,dy))
        end
    end
    return items
end
return require("lua.authoring.arguments").exports("S.Space.",M)
