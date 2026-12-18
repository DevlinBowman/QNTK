-- Select only authorized rows from the submitting viewer's final projection.
-- A revision can contain several occurrences, including repeated equal outcomes.
local snapshot = require("lua.symbol").snapshot

local Receipts = {}

-- An ancestor may contain private inputs. Even a link to its existence
-- requires the game's explicit permission for this viewer and outcome.
local function identity(entry)
    return {revision=entry.revision,occurrence=entry.event}
end

function Receipts.attach(row,entry,session,actor,policy)
    assert(row.evidence==nil,"receipt history reserves row.evidence")
    local evidence = identity(entry)
    if policy.causes then
        local causes = {}
        for _,cause in ipairs(session:ancestry(entry.event).calls) do
            if cause.event~=entry.event and policy.causes(cause,actor,session,entry)==true then
                if entry.kind=="finish" and cause.event==entry.parent then
                    evidence.invocation = cause.event
                else
                    causes[#causes+1] = identity(cause)
                end
            end
        end
        evidence.causes = causes
    end
    if policy.packets then
        local packets = {}
        for i,opening in ipairs(session:packet_path(entry.event)) do
            if policy.packets(opening,actor,session,entry,i==1)==true then
                local link = identity(opening)
                link.direct = i==1
                packets[#packets+1] = link
            end
        end
        evidence.packets = packets
    end
    local result = {evidence=evidence}
    for key,value in pairs(row) do result[key] = value end
    return result
end

function Receipts.publish(evidence,ref)
    evidence.occurrence = ref(evidence.occurrence,"occurrence")
    if evidence.invocation then evidence.invocation = ref(evidence.invocation,"occurrence") end
    for _,key in ipairs({"causes","packets"}) do
        for _,link in ipairs(evidence[key] or {}) do
            link.occurrence = ref(link.occurrence,"occurrence")
        end
    end
end

local function fields(surface)
    local keys,seen = {},{}
    for _,field in ipairs(surface.fields or {}) do
        local key = field.key
        if key then
            assert(not (seen[key] and (seen[key].receipts or field.receipts)),
                "duplicate receipt history field "..tostring(key))
            seen[key] = field
            if field.receipts then keys[#keys+1] = key end
        end
    end
    return keys
end

-- Both lookups operate on the final presented data. Neither reconstructs
-- omitted rows nor issues fresh references on behalf of the viewer.
local function collect(keys,state,include)
    local results = {}
    for _,key in ipairs(keys) do
        local rows = state.view[key]
        if rows then
            local selected = {}
            for _,row in ipairs(rows) do
                if row.evidence and include(row.evidence) then
                    selected[#selected+1] = snapshot(row)
                end
            end
            results[key] = selected
        end
    end
    return results
end

function Receipts.bind(surface)
    local keys = fields(surface)
    if #keys==0 then return end
    return function(state,revision)
        assert(state.revision==revision,"stale participant view")
        return collect(keys,state,function(evidence) return evidence.revision==revision end)
    end
end

function Receipts.consequences(surface,state,occurrence)
    assert(type(occurrence)=="string","expected a published occurrence")
    return collect(fields(surface),state,function(evidence)
        for _,cause in ipairs(evidence.causes or {}) do
            if cause.occurrence==occurrence then return true end
        end
    end)
end

-- A packet is addressable only through this participant's published links.
-- Hidden, stale and foreign references have the same unavailable answer.
function Receipts.packetMembers(surface,state,opening,nested)
    assert(type(opening)=="string","expected a published packet")
    assert(nested==nil or type(nested)=="boolean","expected a nested membership flag")
    local visible = false
    local rows = collect(fields(surface),state,function(evidence)
        for _,link in ipairs(evidence.packets or {}) do
            if link.occurrence==opening then
                visible = true
                return link.direct or nested
            end
        end
    end)
    if not visible then return nil,"unavailable" end
    return rows
end

return Receipts
