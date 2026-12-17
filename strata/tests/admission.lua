-- Attack the boundary between declarative input and executable programs, including recursive reactions.
local Session = require("lua.strata")
local a = require("lua.author")

local function spec(steps, rules)
    return {
        entities = {{id = 1}},
        fields = {{"count", "int", 0}},
        definitions = {{kind = "command", name = "Run", body = steps}},
        rules = rules,
    }
end

local function reject(definition, reason)
    local ok, message = pcall(Session.open, arg[1], definition)
    assert(not ok and message:find(reason, 1, true), tostring(message))
end

reject(spec(nil), "missing body")
reject(spec({a.finish(1)}), "unused values")
reject(spec({a.invoke("Absent")}), "unknown definition")
reject(spec({a.set(1, "count", 1)}), "operand type mismatch")
reject(spec({a.set(a.actor(), "count", a.ref(1))}), "operand type mismatch")
reject(spec({a.guard(5, "bad")}), "operand type mismatch")
reject(spec({a.get(a.actor(), "missing")}), "unknown field")
reject(spec({a.last("Run")}), "no result")
reject(spec({a.last("Run", "absent")}), "no parameter")
reject(spec({a.when(true, {a.let("x", 1)}), a.var("x")}), "unknown local")
reject(spec({a.ref(9)}), "unknown entity")
reject(spec({a.finish(), a.finish()}), "after return")
reject(spec({a.emit("Run")}), "incorrect invocation")
reject(spec({a.finish()}, {
    {phase = "before", name = "Forbidden", on = "Run", body = {a.set(a.actor(), "count", 1)}},
}), "only inspect or amend")
reject(spec({a.finish()}, {
    {phase = "after", name = "Late", on = "Run", body = {a.amend("x", 1)}},
}), "no parameter")

local cycle = spec({a.set(a.actor(), "count", 10), a.finish()}, {
    {phase = "after", name = "Again", on = "Run", body = {a.invoke("Run")}},
})
local s = Session.open(arg[1], cycle)
local result, why = s:submit(1, "Run", {})
assert(not result and why == "operation depth exceeded")
assert(s:revision() == 0 and s:size() == 0 and s:get(1, "count") == 0)

reject(spec({a.discard(a.filter(a.entities(),"e",a.eq(a.sample(0,1),1))),a.finish()}),"read only")
reject(spec({a.discard(a.filter(a.entities(),"e",a.eq(a.prompt("x",a.actor(),0,1),1))),a.finish()}),
    "cannot suspend")

-- A journal coordinate and a captured occurrence cannot be substituted for each other.
reject(spec({a.discard(a.eq(a.history("Run"),0)),a.finish()}),"operand type mismatch")
reject(spec({a.discard(a.at(1,a.actor(),"count")),a.finish()}),"operand type mismatch")
reject(spec({a.discard(a.add(a.anchor(),1)),a.finish()}),"operand type mismatch")

reject(spec({a.discard(a.lookup("count",true)),a.finish()}),"operand type mismatch")
local invalidList=spec({a.discard(a.lookup("members",a.empty())),a.finish()})
invalidList.fields={{"members","list",0}}
reject(invalidList,"lookup requires a scalar field")
