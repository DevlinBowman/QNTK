-- Browse live attachments by name, or jump directly to a recorded play.
-- Only the host retains the specific mounted visit behind a row.
local Rows = require("inspector.inspection.rows")
local Motion = require("inspector.motion")
local Motions = {}

function Motions.title(name)
    return (name:gsub("_"," "):gsub("^%l",string.upper))
end

function Motions.label(owner,key)
    local ok,label = pcall(owner.property,owner,"label")
    return ok and type(label)=="string" and label~="" and label or key
end

local function link(region,name)
    return {region=region,name=name}
end

function Motions.attachments(rows,region)
    local names = Motion.names(region.owner)
    for _,name in ipairs(names) do
        rows:add(Motions.title(name),Motion.kind(region.owner,name),link(region,name))
    end
    if #names==0 then rows:add("Select target",region.key,{region=region}) end
end

local function targets(regions,name,offset,preview,hover)
    local rows = Rows.new("Motion / "..Motions.title(name),offset)
    local focus
    for _,region in ipairs(regions) do
        local owner = region.owner
        local kind = Motion.kind(owner,name)
        if kind then
            if hover and hover.path==region.path then focus=rows.count+1 end
            local ready = preview and preview:find(owner,name)
            rows:add(Motions.label(owner,region.key),ready and "Ready · "..kind or kind,link(region,name))
        end
    end
    if focus then
        local start = Rows.reveal(offset,focus,rows.count)
        if start~=offset then return targets(regions,name,start,preview) end
    end
    return rows
end

function Motions.read(regions,cursor,preview,hover)
    local name = cursor.path[1]
    if name then return targets(regions,name,cursor.offset,preview,hover) end
    local rows = Rows.new("Motion",cursor.offset)
    local groups,ready = {},{}
    for _,region in ipairs(regions) do
        local owner = region.owner
        for _,key in ipairs(Motion.names(owner)) do
            local kind = Motion.kind(owner,key)
            local group = groups[key] or {kind=kind,count=0}
            if group.kind~=kind then group.kind="Mixed" end
            group.count = group.count+1
            groups[key] = group
            local play = preview and preview:find(owner,key)
            if play then ready[play]=region end
        end
    end
    for _,play in ipairs(preview and preview.recent or {}) do
        local region = ready[play]
        if region then
            rows:add(Motions.label(region.owner,region.key),"Ready · "..Motions.title(play.name),link(region,play.name))
        end
    end
    for _,key in ipairs(Rows.keys(groups)) do
        local group = groups[key]
        rows:add(Motions.title(key),group.kind.." · "..group.count,{key=key})
    end
    if rows.count==0 then rows:add("No attached motions","") end
    return rows
end

return Motions
