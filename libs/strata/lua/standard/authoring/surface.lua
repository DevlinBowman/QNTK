-- Derive one direct spelling per public callable. Preserve the owning
-- modules and the original functions, including arity checks and identity.
local scopeOf=require("lua.standard.authoring.scopes")
local Surface={scopeOf=scopeOf}
local concise={
    ["Selection.define"]="Select",
    ["Selection.world"]="Filter",
    ["Selection.any"]="Any", ["Selection.none"]="None", ["Selection.all"]="All",
    ["Selection.count"]="Count", ["Selection.did"]="Did", ["Selection.without"]="Without",
    ["Symbols.define"]="Symbol", ["Symbols.executable"]="Executable", ["Symbols.catalog"]="Catalog",
    ["Symbols.binding"]="Binding", ["Symbols.describe"]="DescribeSymbol",
    ["Zone.populate"]="Populate", ["Reactions.on"]="On",
    ["Definition.rule"]="EventRule", ["Definition.route"]="DispatchRoute",
    ["Rulebook.action"]="RulebookAction", ["Rulebook.concept"]="RulebookConcept",
    ["Rulebook.publish"]="PublishRulebook",
    ["Space.movement.facts"]="MovementFacts", ["Space.movement.inspect"]="InspectMovement",
    ["Space.movement.same"]="SamePosition", ["Space.movement.to"]="MoveTo",
    ["Space.movement.destination"]="Destination", ["Space.movement.destinations"]="Destinations",
    ["Time.choice"]="ClockChoice", ["Time.preview"]="PreviewTransition",
    ["Time.transition"]="Transition",
}

local function title(name)
    return (name:gsub("_(%w)",string.upper):gsub("^%l",string.upper))
end

local function direct(path)
    if concise[path] then return concise[path] end
    local family,key=path:match("^(.+)%.([^.]+)$")
    if not family then return title(path) end
    if family=="Space" or family=="Space.movement" or family=="Time" or family=="Definition"
        or family=="Rulebook" or family=="Prefabs" then
        return title(key)
    end
    local prefix=family:gsub("%.","")
    if key=="define" then return "Define"..prefix end
    return prefix..title(key)
end

local function visit(group,prefix,add,parents)
    assert(not parents[group],"cyclic standard export "..prefix)
    parents[group]=true
    for key,value in pairs(group) do
        if type(key)=="string" and key~="__index" then
            local path=prefix..key
            if type(value)=="function" then add(direct(path),value,path)
            elseif type(value)=="table" then visit(value,path..".",add,parents) end
        end
    end
    parents[group]=nil
end

-- The public module lists scoped references. Publish their short names
-- and retain older grouped paths without copying or wrapping a function.
function Surface.publish(standard,sections)
    local api={}
    for scope,section in pairs(sections) do
        api[scope]=section
        for name,value in pairs(section) do
            assert(not api[name] or api[name]==value,"conflicting standard name "..name)
            api[name]=value
        end
    end
    for key,value in pairs(standard) do
        if sections[key] then
            for name,member in pairs(value) do
                assert(not api[key][name] or api[key][name]==member,"conflicting standard member "..name)
                api[key][name]=member
            end
        else
            assert(not api[key] or api[key]==value,"conflicting standard name "..key)
            api[key]=value
        end
    end
    api.Definition=require("lua.standard.definition")
    api.Rulebook=require("lua.standard.rulebook")
    api.Content=require("lua.standard.content")
    api.Author=require("lua.author")
    return api
end

-- Generate the public module from the owners alone. The independent walk
-- lets the inventory detect missing exports even when the module is stale.
function Surface.expose(standard)
    local names,owners,sections={},{},{}
    local function add(name,value,path)
        local previous=owners[name]
        if previous and previous.value~=value then
            error("conflicting standard name "..name.." for "..previous.path.." and "..path)
        end
        local scope=scopeOf(path)
        sections[scope]=sections[scope] or {}
        sections[scope][name]=value
        owners[name],names[path]={path=path,value=value},name
    end
    visit(standard,"",add,{})
    for _,name in ipairs({"Definition","Rulebook","Content"}) do
        visit(require("lua.standard."..name:lower()),name..".",add,{})
    end
    return Surface.publish(standard,sections),names
end

-- Use the same paths for setup provenance, the live reference and editor tooling.
function Surface.provider(path)
    local scope = scopeOf(path)
    return {scope = scope, name = direct(path), path = path}
end

function Surface.signature(fn)
    fn = require("lua.authoring.arguments").declaration(fn)
    local info = debug.getinfo(fn, "Su")
    local params = {}
    for i = 1, info.nparams do
        params[i] = debug.getlocal(fn, i) or ("arg" .. i)
    end
    if info.isvararg then params[#params + 1] = "..." end

    local path = info.source:gsub("^@%./", "")
    return params, path, info.linedefined
end

-- Build this only on request. Multiple spellings of one export share a row.
function Surface.directory()
    local standard, names = Surface.expose(require("lua.standard.authoring.library"))
    local scopes = {}
    for path, name in pairs(names) do
        local scope, purpose, rank = scopeOf(path)
        local section = scopes[rank] or {name = scope, purpose = purpose, calls = {}}
        scopes[rank] = section

        local entry = section.calls[name]
        if not entry then
            local params, file, line = Surface.signature(standard[scope][name])
            entry = {parameters = params, file = file:match("(lua/.*)$") or file, line = line, paths = {}}
            section.calls[name] = entry
        end
        table.insert(entry.paths, path)
        table.sort(entry.paths)
    end
    return scopes
end

return Surface
