-- Assemble public projections from native queries and events. The game
-- decides which groups and additional event fields are safe to disclose.
local View = {}

function View.incoming(session,actor,query,groups)
    local index = {}
    for _,group in ipairs(groups) do
        for _,target in ipairs(group.targets) do
            for _,source in ipairs(group.sources) do
                if session:query(actor,query,{source,target})==1 then
                    local list = index[target] or {}
                    list[#list+1] = source
                    index[target] = list
                end
            end
        end
    end
    return index
end

-- Only a game projection can disclose an occurrence. Attach identity after
-- filtering and translate it in the same viewer frame as the row's references.
local function evidenced(row,entry)
    assert(row.evidence==nil,"receipt history reserves row.evidence")
    local result = {evidence={revision=entry.revision,occurrence=entry.event}}
    for key,value in pairs(row) do result[key] = value end
    return result
end

local function historyField(key,event,describe,translate,receipts)
    local function project(session,actor)
        local rows = {}
        for _,id in ipairs(session:events(event)) do
            local entry = session:occurrence(id)
            local row = describe(entry,actor,session)
            if row~=nil then
                assert(type(row)=="table","expected a history row or nil")
                rows[#rows+1] = receipts and evidenced(row,entry) or row
            end
        end
        return rows
    end
    local function publish(rows,ref)
        for _,row in ipairs(rows) do
            if translate then translate(row,ref) end
            if receipts then
                row.evidence.occurrence = ref(row.evidence.occurrence,"occurrence")
            end
        end
    end
    local function withReceipts()
        return historyField(key,event,describe,translate,true)
    end
    return {key=key,project=project,publish=publish,withReceipts=withReceipts,receipts=receipts}
end

function View.facts(key,event,describe,translate)
    assert(type(key)=="string" and key~="","expected a history field key")
    assert(type(describe)=="function","supply a public fact projection")
    assert(translate==nil or type(translate)=="function","expected a reference translator")
    return historyField(key,event,describe,translate)
end

function View.history(route,references,key,event,extend)
    local function describe(entry,actor,session)
        local row = route:project(entry.inputs)
        if extend then extend(row,entry,actor,session) end
        return row
    end
    local function translate(row,ref)
        for _,field in ipairs(references) do row[field] = ref(row[field]) end
    end
    return View.facts(key,event,describe,translate)
end

return View
