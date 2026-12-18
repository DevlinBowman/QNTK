-- Assemble public projections from native queries and events. The game
-- decides which groups and additional event fields are safe to disclose.
local unpackValues = table.unpack or rawget(_G,"unpack")
local Receipts = require("lua.viewer.receipts")
local View = {receipts=Receipts.bind,consequences=Receipts.consequences,packetMembers=Receipts.packetMembers}

-- Resolve only public fields. A caller can supply any ordered list of
-- keys or use the compact route convention with an optional alternative.
function View.locator(fields)
    local keys = fields.keys
    if keys then require("lua.sequence")(keys,"public keys") end
    return function(row)
        if fields.command and row.name~=fields.command then return end
        local data = row.data
        if fields.include and not fields.include(data) then return end
        local function read(key)
            assert(data[key]~=nil,"missing public field "..tostring(key))
            return data[key]
        end
        if keys then
            local path = {}
            for i,key in ipairs(keys) do path[i] = read(key) end
            return path
        end
        local path = {read(fields.source),read(fields.target)}
        for _,key in ipairs(fields.choices or {fields.choice}) do path[#path+1] = read(key) end
        return unpackValues(path)
    end
end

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

local function historyField(key,event,describe,translate,receipts)
    local function project(session,actor)
        local rows = {}
        for _,id in ipairs(session:events(event)) do
            local entry = session:occurrence(id)
            local row = describe(entry,actor,session)
            if row~=nil then
                assert(type(row)=="table","expected a history row or nil")
                if receipts then row = Receipts.attach(row,entry,session,actor,receipts) end
                rows[#rows+1] = row
            end
        end
        return rows
    end
    local function publish(rows,ref)
        for _,row in ipairs(rows) do
            if translate then translate(row,ref) end
            if receipts then Receipts.publish(row.evidence,ref) end
        end
    end
    local function withReceipts(_,options)
        local causes = options and options.causes
        assert(causes==nil or type(causes)=="function","expected a cause disclosure predicate")
        local packets = options and options.packets
        assert(packets==nil or type(packets)=="function","expected a packet disclosure predicate")
        return historyField(key,event,describe,translate,{causes=causes,packets=packets})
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

return require("lua.authoring.arguments").exports("S.View.",View)
