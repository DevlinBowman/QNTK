-- Promote the facts recorded under a call without guessing consequences
-- from writes. Each link still leads to its original journal location.
local Inputs = require("lua.inputs")
local Rows = require("developer.inspection.rows")
local Relationships = require("developer.strata.relationships")
local Outcomes = {}

function Outcomes.index(trace,pos,parent)
    local s = trace.session
    while parent>0 do
        local entry = s:entry(parent)
        if entry.kind=="begin" then
            local list = trace.facts[parent] or {}
            trace.facts[parent] = list
            list[#list+1] = pos
            local definition = trace.catalog.Definitions[entry.name]
            if entry.member=="interrupt" or (definition and definition.kind=="command") then break end
        end
        parent = entry.parent
    end
end

function Outcomes.summary(trace,pos)
    local list = trace.facts[pos]
    if not list then return end
    local names = {}
    for i=1,math.min(4,#list) do names[i]=trace.session:entry(list[i]).name end
    if #list>4 then names[5]="+"..(#list-4) end
    return table.concat(names," · ")
end

local function display(trace,value,link)
    if link and link.object then
        return trace.labels[link.object] or "Object #"..link.object
    end
    if link and link.route then
        local pos = link.route[1]
        return pos.." · "..trace.session:entry(pos).name
    end
    if type(value)=="table" then return #value.." items" end
    return Rows.scalar(value)
end

local function keys(trace,item)
    local def = trace.catalog.Definitions[item.name]
    return def and Inputs.parameters(def.parameters) or Rows.keys(item.inputs or {})
end

function Outcomes.inputs(trace,rows,item)
    local links = Relationships.arguments(trace,item) or {}
    for _,key in ipairs(keys(trace,item)) do
        rows:add(key,display(trace,item.inputs[key],links[key]),links[key])
    end
end

local function describe(trace,item)
    local links = Relationships.arguments(trace,item) or {}
    local parts,seen = {},{}
    for _,key in ipairs(keys(trace,item)) do
        local link = links[key]
        if link and link.object and not seen[link.object] then
            seen[link.object] = true
            parts[#parts+1] = display(trace,item.inputs[key],link)
        end
    end
    if #parts>0 then return table.concat(parts," · ") end
    return "Event "..trace.session:position(item.event)
end

function Outcomes.append(trace,rows,pos)
    local list = trace.facts[pos] or {}
    rows:append(#list,function(i)
        local index = list[i]
        local s = trace.session
        local item = s:occurrence(s:event(index))
        return item.name,describe(trace,item),{key=index,kind="fact"}
    end)
end

return Outcomes
