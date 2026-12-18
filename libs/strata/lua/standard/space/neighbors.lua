-- Build a constant number of indexed reads for a square grid's immediate
-- neighborhood. Choice order and identity order are explicit alternatives.
local a=require("lua.author")
local cardinal={{0,-1},{1,0},{0,1},{-1,0}}
local corners={{1,-1},{1,1},{-1,1},{-1,-1}}

local function construct(zone,origin,options)
    options=options or {}
    local lookup=options.members and zone.offsetMembers or zone.offsetCells
    assert(options.order==nil or options.order=="identity" or options.order=="direction","invalid neighbor order")
    local merge=options.order=="identity" and a.merge_ids or a.union
    local items=options.center and lookup(origin,0,0) or a.empty()
    local function include(offsets)
        for _,offset in ipairs(offsets) do
            items=merge(items,lookup(origin,offset[1],offset[2]))
        end
    end
    include(cardinal)
    if zone.adjacency=="diagonal" then include(corners) end
    return items
end
return require("lua.authoring.arguments").call("S.Space.neighbors",construct)
