-- A condition on a repeated action must survive its builder, the parent
-- assembler and final program selection, even when two uses look identical.
local Q = require("qntk")
local P = Q.Parameter
local S = require("lua.standard.symbols")
local a = require("lua.author")
local D = require("lua.standard.definition")
local Restricted = S.define("Condition","Restricted")
local Ship = S.define("Operation","Ship")
local Task = Q.Action "Task" {requires=P.optional(P.many(P.oneOf {Restricted}))}
local Job = Q.Concept "Job" {steps=P.many(Task.check)}

local function restriction(use,context,derive)
    local checks = {}
    for i in ipairs(use.requires or {}) do
        checks[i] = derive("requires."..i,function(condition)
            assert(condition==Restricted)
            return a.guard(a.eq(a.actor(),a.ref(context)),"restricted")
        end)
    end
    return {checks=checks,ship=a.invoke(Ship)}
end

local function compose(builder,assemble)
    local Carry = Task:define "Carry" {build=builder}
    local use = Carry {requires={Restricted,Restricted}}
    local job = Job "Delivery" {steps={use,use,Carry {}}}
    local graph = S.catalog()
    local parts = Task:compose(job,"steps",1,graph:scope(job),assemble)
    return graph,job,parts
end

local function program(graph,job,parts)
    local body = {}
    for i,part in ipairs(parts) do
        local steps = {}
        for _,check in ipairs(part.checks) do steps[#steps+1] = check end
        steps[#steps+1] = part.ship
        body[i] = a.when(i==2,steps)
    end
    local command = D.command("Run","",body)
    command.declaration = job
    return graph:compile {entities={{id=1},{id=2}},definitions={command,D.procedure(Ship,"",{})}}
end

local function rejects(field,fn)
    local ok,why = pcall(fn)
    assert(not ok and tostring(why):find(field,1,true),field.." should fail, got "..tostring(why))
end

rejects("Delivery.steps.1.requires.1",function()
    compose(function(use)
        if use.requires then assert(use.requires[1]==Restricted) end
        return a.invoke(Ship)
    end)
end)
rejects("Delivery.steps.1.requires.2",function()
    compose(restriction,function(part)
        part.checks[2] = nil
        return part
    end)
end)
rejects("Delivery.steps.2.requires.1",function()
    local graph,job,parts = compose(restriction)
    parts[2].checks = parts[1].checks
    program(graph,job,parts)
end)

rejects("changed declaration instruction",function()
    compose(restriction,function(part)
        if part.checks[1] then part.checks[1].inputs = {true} end
        return part
    end)
end)
rejects("changed linked declaration instruction",function()
    local graph,job,parts = compose(restriction)
    parts[2].checks[1].inputs = {true}
    program(graph,job,parts)
end)

rejects("foreign declaration input",function()
    local graph,job,parts = compose(restriction)
    local _,_,other = compose(restriction)
    parts[2].checks = other[2].checks
    program(graph,job,parts)
end)

local function exercise(builder,assemble)
    local graph,job,parts = compose(builder,assemble)
    local book = program(graph,job,parts)
    local s = Q.strata.open(arg[1],book)
    local before = s:save()
    assert(not s:submit(2,"Run",{}) and before==s:save())
    assert(s:submit(1,"Run",{}))
    local function check(session)
        local events = session:events("Ship")
        assert(#events==1 and session:occurrence(events[1]).application.site=="steps.2")
        local uses = S.usedBy(session,Restricted)
        assert(#uses==4 and uses[3].site=="steps.2.requires.1" and uses[4].site=="steps.2.requires.2")
    end
    check(s)
    check(s:restore(s:save()))
    check(s:replay())
end
exercise(restriction)
exercise(function() return a.invoke(Ship) end,function(ship,use,derive)
    return {ship=ship,checks=restriction(use,1,derive).checks}
end)
print("Named restrictions survive repeated sites, parent assembly, final selection, restore and replay")
