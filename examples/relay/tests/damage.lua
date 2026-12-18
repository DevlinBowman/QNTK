-- Prove that a stand-alone strike rewards only the destruction it caused.
-- The same action can also run without any bounty consumer.
local D = require("lua.standard.definition")
local a = require("lua.author")
local engine = require("lua.strata")
local damage = require("rules.damage")
local strike = require("rules.strike")
local C = require("lua.standard.content")
local unit = a.arg("unit")
local function book()
    local base = damage({
        fields={{"armor","int",1}},
        entities={{id=1},{id=2,hp=2},{id=3}},
        definitions={
            D.fact("Earned","unit:ref cause:event"),
            D.export(D.procedure("Reward","unit:ref cause:event",{a.emit("Earned",unit,a.arg("cause"))})),
            D.command("Attack","unit:ref amount:int",{a.invoke("Strike",unit,a.arg("amount"))}),
            D.command("Inline","unit:ref amount:int",{a.invoke("Volley",unit,a.arg("amount"))}),
            D.command("Direct","unit:ref amount:int",{a.invoke("Damage",unit,a.arg("amount"))}),
        },
    },{cover={priority=1,where=a.eq(unit,a.ref(1)),value=a.ref(2)}})
    local inline = D.ability("Volley","unit:ref amount:int",strike.steps(unit,a.arg("amount")))
    return C.install(strike.install(base),inline)
end

local function verify(s)
    local calls = s:events("Damage")
    assert(#calls==3 and #s:events("Earned")==1)
    local killed = s:latest("Destroyed")
    local reward = s:latest("Earned").inputs
    assert(reward.unit==2 and reward.cause==killed.event)
    assert(s:outcomes(calls[2],"Destroyed")[1]==killed.event)
    assert(#s:outcomes(calls[3],"Destroyed")==0)
    local trace = s:explain(killed.event)
    assert(trace.completion.event==calls[2])
    local hit = s:occurrence(s:outcomes(calls[2],"Hit")[1])
    assert(hit.inputs.unit==2 and hit.inputs.applied==2 and hit.inputs.requested==8)
    assert(s:get(1,"hp")==5 and s:get(2,"hp")==0 and s:get(3,"hp")==4)
end

for _,command in ipairs({"Direct","Inline","Attack"}) do
    local s = engine.open(arg[1],book())
    assert(s:submit(1,command,{1,1}))
    assert(s:latest("Hit").inputs.applied==0 and #s:events("Destroyed")==0)
    assert(s:submit(1,command,{1,8}))
    assert(s:submit(1,command,{3,2}))
    local saved = s:save()
    assert(not s:submit(1,command,{1,1}) and s:save()==saved)
    if command~="Direct" then
        verify(s)
        verify(s:replay())
        verify(s:restore(saved))
    else
        assert(#s:events("Earned")==0 and #s:events("Destroyed")==1)
        assert(s:get(1,"hp")==5 and s:get(2,"hp")==0 and s:get(3,"hp")==4)
    end
end
