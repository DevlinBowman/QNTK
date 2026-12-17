-- Follow the same repeated application from its builder to native compilation
-- and execution. Every failure must report evidence available at that boundary.
local Q = require("qntk")
local S = require("lua.standard.symbols")
local D = require("lua.standard.definition")
local C = require("lua.standard.content")
local a = require("lua.author")
local lib = arg[1]
local Ship = S.define("Operation","Ship")
local Task = Q.Action "Task" {amount=Q.Parameter.integer(0,9)}
local Job = Q.Concept "Job" {steps=Q.Parameter.many(Task.check)}

local function build(mode)
    local function carry(use,context,get)
        context.index = context.index+1
        if context.index==2 then
            if mode=="verify" then use.amount=4 end
            if mode=="build" then error("unavailable route") end
            if mode=="derive" then return get("ammount") end
            if mode=="field" then return a.set(a.actor(),"missing",get("amount")) end
            if mode=="lower" then return a.invoke(Ship,3) end
            if mode=="nested" then return build("build") end
        end
        return a.invoke(Ship,get("amount"))
    end
    local function assemble(part)
        if mode=="assemble" then error("unsupported contribution") end
        return part
    end
    local Carry = Task:define "Carry" {build=carry}
    local use = Carry {amount=3}
    local policy = Job(mode=="nested" and "Outer" or "Delivery") {steps={use,use}}
    local graph = S.catalog()
    local parts = Task:compose(policy,"steps",{index=0},graph:scope(policy),assemble)
    local body = {parts[2],a.when(false,{parts[1]})}
    if mode=="publish" then body = {parts[1]} end
    local command = D.command("Run","",body)
    command.declaration = policy
    local params = mode=="compile" and "parcel:ref" or "amount:int"
    return graph:compile {entities={{id=1}},definitions={command,D.procedure(Ship,params,{})}}
end

local function check(mode,phase,site,parameter)
    local seen
    local ok,errors = Q.strata.check(lib,function() return build(mode) end,function(row) seen=row end)
    assert(not ok and #errors==1 and errors[1]==seen)
    local app = assert(seen.application,seen.message)
    assert(app.owner=="Concept.Delivery" and app.definition=="Action.Carry" and app.role=="steps")
    assert(app.site==site and seen.phase==phase and seen.parameter==parameter,seen.message)
    assert(seen.message:find("Delivery."..site,1,true) and seen.message:find("Action.Carry",1,true))
    assert(seen.cause and seen.stage=="compile" and seen.outcome=="rejected")
    if phase~="compile" then assert(seen.code=="compile.authoring") end
    return seen
end

local second = "steps.2"
local first = check("build","build",second)
assert(first.cause:find("unavailable route",1,true))
first.application.site = "edited"
local nested = check("nested","build",second)
assert(#nested.callers==1 and nested.callers[1].owner=="Concept.Outer")
assert(nested.callers[1].site==second and nested.message:find("Outer.steps.2",1,true))
check("assemble","assemble","steps.1")
check("verify","verify",second)
check("derive","derive",second,"ammount")
check("lower","lower",second,"amount")
check("publish","publish",second,"amount")
local native = check("compile","compile",second)
assert(native.code=="compile.invalid" and native.instruction==2 and native.operation=="Run")
assert(native.operand=="Ship" and native.opcode=="call" and native.hint)
assert(native.application.argument=="steps.2.name")

-- A primitive has no executable call edge. Its diagnostic still belongs
-- to the original use, even if another instruction preceded it.
local field = check("field","compile",second)
assert(field.code=="compile.unknown_field" and field.constraint=="missing")
assert(field.opcode=="set" and field.detail and not field.application.argument)
local changed = build("field")
changed.definitions[1].body[1].applicationSite.site = "steps.1"
local accepted,invalid = Q.strata.check(lib,changed)
assert(not accepted and not invalid[1].application and invalid[1].code=="compile.authoring")

local function exercise(session)
    local events = session:events("Ship")
    assert(#events==1)
    local app = session:occurrence(events[1]).application
    for k,v in pairs(native.application) do assert(app[k]==v,k) end
end
local session = Q.strata.open(lib,build())
assert(session:submit(1,"Run",{}))
exercise(session)
exercise(session:restore(session:save()))
exercise(session:replay())

-- An expansion can have an independent interface lookup failure. Keep both.
local valid,issues = C.check(lib,{entities={{id=1}},definitions={}},function(api)
    assert(not api.Absent)
    return build("build")
end)
assert(not valid and issues[1].unpublished[1]=="Absent" and issues[1].application.site==second)

-- A later, unrelated command has no authored use. Never guess from its name.
local plain = D.command("Run","",{a.invoke("Ship",3)})
local ok,reports = Q.strata.check(lib,{entities={{id=1}},definitions={plain,D.procedure("Ship","parcel:ref",{})}})
assert(not ok and reports[1].operation=="Run" and not reports[1].application)
print("Application diagnostics agree across composition, publication, native admission and history")
