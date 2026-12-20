-- Check the complete surface against the owners. An alias may never
-- replace a different method, strip a guard or install game vocabulary.
local S=require("lua.standard")
local surface=require("lua.standard.authoring.surface")
local original=require("lua.standard.authoring.library")
local derived,names=surface.expose(original)
local Strata=require("strata")
assert(S==Strata.Std and Strata==require("lua.strata"))
assert(S.Move==S.Space.movement.move and S.Place==S.Space.movement.place)
assert(S.Exchange==S.Space.movement.exchange and S.Grid==S.Space.grid)
assert(S.Select==S.Selection.define and S.MatchGrid==S.Space.matchGrid)
assert(S.RulebookAction==S.Rulebook.action and S.EventRule==S.Definition.rule)
assert(S.Command==S.Definition.command and S.Compose==S.compose)
assert(S.Offsets==S.Space.offsets and S.Piece==nil)
local admitted,reason=pcall(S.Move,nil,"Move",{},nil)
assert(not admitted and tostring(reason):find("too many arguments",1,true))
assert(S.Space.Move==S.Move and S.Time.Clock==S.Clock)
assert(S.Turns.DefineAllowance==S.Allowance.define and S.Choices.Select==S.Select)
-- Naming a read must leave the instruction in authored records unchanged.
local a=S.Author
local field=a.get(a.ref(1),"score")
local function sameShape(read,op)
    assert(read.op==op and #read.inputs==1)
    for key in pairs(read) do
        assert(key=="op" or key=="name" or key=="inputs","extra read metadata "..key)
    end
end
sameShape(field,"get")
local query=S.Symbol("Query","Score",{params="unit:ref",returns="int"})
sameShape(a.invoke(query,a.ref(1)),"call")
local expected={}
local function check(group,prefix)
    for key,value in pairs(group) do
        if type(key)=="string" and key~="__index" then
            local path=prefix..key
            if type(value)=="function" then
                local name=assert(names[path],path)
                assert(S[name]==value and derived[name]==value and S[surface.scopeOf(path)][name]==value,path)
                assert(not expected[name] or expected[name]==value,name)
                expected[name]=value
            elseif type(value)=="table" then check(value,path..".") end
        end
    end
end
check(original,"")
for _,name in ipairs({"Content","Definition","Rulebook"}) do
    check(require("lua.standard."..name:lower()),name..".")
end
for key,value in pairs(S) do
    if type(value)=="function" and key:match("^%u") then assert(expected[key]==value,key) end
end
-- Inspection and the reference generator must see the same callable paths.
local listed = {}
for _, scope in ipairs(surface.directory()) do
    for name, call in pairs(scope.calls) do
        assert(S[scope.name][name] == expected[name])
        assert(call.file:match("^lua/") and call.line > 0)
        for _, path in ipairs(call.paths) do
            local provider = surface.provider(path)
            assert(provider.name == name and provider.scope == scope.name)
            assert(not listed[path] and names[path] == name)
            listed[path] = name
        end
    end
end
for path, name in pairs(names) do assert(listed[path] == name, path) end

local ok,why=pcall(surface.expose,{Space={move=function() end,movement={move=S.Move}}})
assert(not ok and why:find("conflicting standard name Move",1,true))
