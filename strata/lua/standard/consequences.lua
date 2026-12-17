-- Discover possible public facts from executable declaration bodies. Follow
-- synchronous helpers but respect the boundary of a nested action or chain.
local signature=require("lua.inputs").signature
local a=require("lua.author")
local Symbol=require("lua.symbol")
local M={}

local function edges(def,routes,owners)
    local facts,calls={},{}
    for _,token in ipairs(a.lower(def.body,owners)) do
        local op,name=token.op,token.name
        if op=="emit" or op=="publish" then facts[name]=true
        elseif op=="call" or op=="attempt" or op=="again" then calls[name]=true
        elseif op=="dispatch" then
            for _,target in ipairs(routes[name] or {}) do calls[target]=true end
        end
    end
    return {facts=facts,calls=calls}
end

function M.index(book)
    local defs,routes,graph,after={},{},{},{}
    local owners=Symbol.programs(book.definitions)
    for _,rule in ipairs(book.rules or {}) do
        if rule.phase=="after" then
            local list=after[rule.on] or {}
            list[#list+1]=rule
            after[rule.on]=list
        end
    end
    for _,def in ipairs(book.definitions) do defs[def.name]=def end
    for _,route in ipairs(book.routes or {}) do
        local group=routes[route.family] or {}
        group[#group+1]=route.definition
        routes[route.family]=group
    end
    local function follow(program,pending)
        graph[program]=graph[program] or edges(program,routes,owners)
        for event in pairs(graph[program].facts) do pending[#pending+1]=event end
        for target in pairs(graph[program].calls) do pending[#pending+1]=target end
    end
    local function producers(root)
        local pending,seen,found={root},{},{}
        while #pending>0 do
            local name=table.remove(pending)
            local def=defs[name]
            if not seen[name] and def and (root==name or not def.scope) then
                seen[name]=true
                if def.kind=="procedure" then follow(def,pending) end
                if def.kind=="fact" and def.context then found[name]=def end
                -- The root completes before its own reactions. A helper's
                -- or fact's inline reactions run inside the same window.
                if name~=root then
                    for _,rule in ipairs(after[name] or {}) do follow(rule,pending) end
                end
            end
        end
        return found
    end
    return {definitions=defs,produces=producers,owners=owners}
end

function M.describe(book,rows)
    local index=M.index(book)
    for _,row in ipairs(rows) do
        if row.kind=="procedure" then
            local events={}
            for name in pairs(index.produces(row.name)) do events[#events+1]=name end
            table.sort(events)
            row.produces=events
        end
    end
end

-- A sum needs one public integer quantity. Restricting it to a participant
-- also requires an unambiguous public subject and a reference input.
function M.field(fields,event,role,kind)
    local name
    for _,value in ipairs(fields) do
        if value.role==role and (not kind or value.type==kind) then
            if name then return nil,"ambiguous "..role.." on "..event end
            name=value.name
        end
    end
    if not name then return nil,"no public "..role.." on "..event end
    return name
end

-- A tool can preview a projection from detached public data. Installation
-- checks the same contract again against the executable book.
function M.projection(name,event,fields,subject,inputType)
    if not fields then return nil,name.." has no public consequence "..event end
    local quantity,why=M.field(fields,event,"quantity","int")
    if not quantity then return nil,why end
    local result={event=event,quantity=quantity}
    if subject~=nil then
        if inputType~="ref" then return nil,"expected reference input "..subject.." on "..name end
        local target,reason=M.field(fields,event,"subject","ref")
        if not target then return nil,reason end
        result.subject,result.target=subject,target
    end
    return result
end

local function lookup(index,reference)
    return index.definitions[Symbol.programName(index.owners,reference)]
end

function M.fact(index,reference)
    local fact=lookup(index,reference)
    assert(fact and fact.kind=="fact" and fact.context,"expected a public occurrence")
    return fact
end

function M.action(index,reference)
    local action=lookup(index,reference)
    assert(action and action.exported and action.kind=="procedure" and action.scope=="action",
        "expected a public action")
    return action
end

function M.resolve(index,name,event,subject)
    local action=M.action(index,name)
    name,event=action.name,M.fact(index,event).name
    local fact=index.produces(name)[event]
    local inputType
    for key,kind in signature(action.params) do
        if key==subject then inputType=kind end
    end
    local result=assert(M.projection(name,event,fact and fact.context,subject,inputType))
    result.action=action
    return result
end
return M
