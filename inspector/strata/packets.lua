-- Index only retained positions. Use Strata's execution ownership for all
-- links, including work resumed outside its original command.
local Rows = require("inspector.inspection.rows")
local Packets = {}

function Packets.index(trace,pos,row,append)
    if row.kind=="identity" then return end
    local s = trace.session
    local event = s:event(pos)
    local opening = s:packet_of(event)
    if opening==0 then return end
    if opening~=event then return append(trace.members,s:position(opening),pos) end
    local app = s:occurrence(event).application
    if not app then return end
    local sites = trace.applications[app.owner] or {}
    trace.applications[app.owner] = sites
    append(sites,app.site,pos)
end

function Packets.links(trace,rows,pos,item)
    local path = trace.session:packet_path(item.event)
    local direct = path[1]
    if not direct then return end
    if direct.event==item.event then
        rows:add("Members",#(trace.members[pos] or {}).." direct",{key="Members"})
        direct = path[2]
        if not direct then return end
    end
    local target = trace.session:position(direct.event)
    rows:add(path[1]==direct and "Packet" or "Enclosing packet",trace:label(target),{tab="trace",route={target}})
end

function Packets.members(trace,pos,offset)
    local rows = Rows.new("Packet "..pos.." / Direct members",offset)
    local list = trace.members[pos] or {}
    rows:append(#list,function(i)
        local target = list[i]
        local label,value,link = trace:label(target)
        link.tab,link.route = "trace",{target}
        return label,value,link
    end)
    return rows
end

return Packets
