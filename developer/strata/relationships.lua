-- Follow only relationships established by Strata's occurrence contract
-- or admitted input signatures. Counters and enum values remain plain data.
local Inputs = require("lua.inputs")
local Relationships = {}

local function event(s,handle)
    if handle and handle~=0 then return {route={s:position(handle)},tab="trace"} end
end

local function object(id)
    if id and id>0 then return {object=id} end
end

function Relationships.arguments(trace,item)
    local definition = trace.catalog.Definitions[item.name]
    if not definition or not item.inputs then return end
    local links = {}
    for key,kind in Inputs.signature(definition.parameters) do
        if kind=="ref" or kind=="optional_ref" or kind=="id" then
            links[key]=object(item.inputs[key])
        elseif kind=="event" then
            links[key]=event(trace.session,item.inputs[key])
        end
    end
    return links
end

function Relationships.occurrence(trace,item,path,depth)
    if path[depth+1]~="Occurrence" or path[depth+3] then return end
    if path[depth+2]=="inputs" then return Relationships.arguments(trace,item) end
    if path[depth+2] then return end
    local s = trace.session
    local links = {subject=object(item.subject),parent=event(s,item.parent),reference=event(s,item.reference)}
    if item.kind=="write" and s:projection_kind(item.name)=="entity" then
        links.before,links.after=object(item.before),object(item.after)
    end
    return links
end

return Relationships
