-- Discover possible public facts from executable declaration bodies. Follow
-- synchronous helpers but respect the boundary of a nested action or chain.
local signature=require("lua.inputs").signature
local a=require("lua.author")
local Symbol=require("lua.symbol")
local M={}

-- A fragment may be inspected before a native library or complete book
-- exists. The frozen catalog checks each installed projection at admission.
local function dispatch(token, routes, compact, children)
    local key = token.inputs and token.inputs[1]
    if compact and type(key) == "table" then key = key.reduction or key end
    if type(key) == "table" and key.op == "int" then key = key.value end

    for value, target in pairs(routes[token.name] or {}) do
        if type(key) ~= "number" or value == key then children[target] = true end
    end
end

local function calls(book, owners)
    local compact = book.history and book.history.mode ~= "inspection"
    local routes, cache = {}, {}
    for _, route in ipairs(book.routes or {}) do
        local group = routes[route.family] or {}
        group[route.key] = route.definition
        routes[route.family] = group
    end

    return function(program, pending)
        local children = cache[program]
        if not children then
            children = {}
            local body = a.body(program, compact)
            for _, token in ipairs(a.lower(body, owners, compact, book.records, program)) do
                local op = token.op
                if op == "dispatch" then
                    dispatch(token, routes, compact, children)
                elseif op == "emit" or op == "publish" or op == "call" or op == "attempt" or op == "again" then
                    children[token.name] = true
                end
            end
            cache[program] = children
        end

        for name in pairs(children) do pending[#pending + 1] = name end
    end
end

function M.index(book)
    local defs, after = {}, {}
    local owners = Symbol.programs(book.definitions)
    local follow = calls(book, owners)

    for _, rule in ipairs(book.rules or {}) do
        if rule.phase == "after" then
            local list = after[rule.on] or {}
            list[#list + 1] = rule
            after[rule.on] = list
        end
    end
    for _, def in ipairs(book.definitions) do defs[def.name] = def end

    local function producers(root)
        local pending, seen, found = {root}, {}, {}
        while #pending > 0 do
            local name = table.remove(pending)
            local def = defs[name]
            if def and not seen[name] and (name == root or not def.scope) then
                seen[name] = true
                if def.kind == "procedure" or def.kind == "command" then follow(def, pending) end
                if def.kind == "fact" and def.context then found[name] = def end

                if name ~= root and def.kind ~= "ability" then
                    for _, rule in ipairs(after[name] or {}) do follow(rule, pending) end
                end
            end
        end
        return found
    end
    return {definitions = defs, produces = producers, owners = owners}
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

function M.publicAction(action)
    return action and action.exported and action.kind == "procedure" and action.scope == "action"
end

function M.action(index, reference)
    local action = lookup(index, reference)
    assert(M.publicAction(action), "expected a public action")
    return action
end

function M.projectAction(action, event, fields, subject)
    local inputType
    for key, kind in signature(action.params) do
        if key == subject then inputType = kind end
    end

    return M.projection(action.name, event, fields, subject, inputType)
end

function M.resolve(index, name, event, subject)
    local action = M.action(index, name)
    local occurrence = M.fact(index, event)
    local fact = index.produces(action.name)[occurrence.name]

    local result = assert(M.projectAction(action, occurrence.name, fact and fact.context, subject))
    result.action = action
    return result
end

return M
