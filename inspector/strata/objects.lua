-- Use Strata's declared reference shapes to link related objects. The
-- displayed square name comes from the mounted UI's own entity binding.
local Rows = require("inspector.inspection.rows")
local Declarations = require("inspector.strata.declarations")

local function origin(session, rows, id)
    local key = tostring(id)
    if not session:has_record("ThingInstance", key) then return end
    local instance = session:record("ThingInstance", key)
    if not instance.concept then return end

    rows:add("Declaration", instance.concept, Declarations.link(instance.concept))
    if instance.collection then
        local route = {"Records", instance.collection, instance.key}
        rows:add("Source", instance.key, {tab = "strata", route = route})
    end
end

local function reference(source,id)
    if not source.live[id] then return tostring(id) end
    local label = source.labels[id]
    return "#"..id..(label and " · "..label or ""),{object=id}
end

local function fields(source,rows,id)
    local s = source.session
    local data = s:at(nil,id,source.catalog.names)
    for _,key in ipairs(source.catalog.names) do
        local item = data[key]
        local kind = source.catalog.Fields[key].type
        if type(item)=="table" then
            rows:add(key,#item.." items · "..kind,{key=key})
        elseif s:projection_kind(key)=="entity" and item~=id then
            local text,link = reference(source,item)
            rows:add(key,text.." · "..kind,link)
        else
            rows:add(key,Rows.scalar(item).." · "..kind)
        end
    end
    return rows
end

local function collection(source,title,id,key,offset)
    local items = source.session:at(nil,id,key)
    local rows = Rows.new(title.." / "..key,offset)
    local references = source.session:projection_kind(key)=="list"
    rows:append(#items,function(i)
        if references then return i,reference(source,items[i]) end
        return i,Rows.scalar(items[i])
    end)
    return rows
end

return function(source,path,offset)
    local id = path[2]
    if not id then
        local rows = Rows.new("Strata / Objects",offset)
        rows:append(#source.ids,function(i)
            local key = source.ids[i]
            local node = source.nodes[key] and source.nodes[key][1]
            local name = source.labels[key] or (node and node.kind) or "No linked UI"
            return "Object #"..key,name,{key=key,entity=key}
        end)
        return rows
    end
    if path[3]==true then return source.trace:history(path,offset) end
    local title = "Strata / "..(source.labels[id] or "Object").." · #"..id
    if source.live[id] and path[3] then return collection(source,title,id,path[3],offset) end
    local rows = Rows.new(title,offset)
    origin(source.session, rows, id)
    rows:add("Changes","Trace this object",{key=true,entity=id})
    for _,node in ipairs(source.nodes[id] or {}) do
        rows:add("UI",node.values.label or node.kind,{path=node.path,entity=id})
    end
    if source.live[id] then return fields(source,rows,id) end
    rows:add("Retired","No live fields")
    return rows
end
