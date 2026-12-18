-- A small Quali-inspired ruleset. The host supplies entities and values separately from these definitions.
local a = require("lua.author")
local target, amount = a.arg("target"), a.arg("amount")
local hp = a.get(target, "hp")
local loss = a.var("loss")

local damage = {
    kind = "command", name = "Damage", params = "target:ref amount:int", result = "int",
    body = {
        a.guard(a.negate(a.lt(a.original("amount"), 0)), "negative damage"),
        a.let("loss", a.min(hp, amount)),
        a.set(target, "hp", a.sub(hp, loss)),
        a.emit("DamageDealt", target, amount),
        a.when(a.lt(0, loss), { a.emit("HPLost", target, loss) }),
        a.finish(amount),
    },
}

local function memory(name, field)
    return {
        kind = "procedure", name = name, params = "target:ref amount:int",
        body = {
            a.set(target, field, a.add(a.get(target, field), amount)),
            a.finish(),
        },
    }
end

local echo = {
    kind = "command", name = "Echo", result = "int",
    body = {
        a.guard(a.seen("Damage"), "no previous Damage"),
        a.finish(a.invoke("Damage", a.last("Damage", "target"), a.last("Damage"))),
    },
}

local rules = {
    { name = "Redirect", phase = "before", on = "Damage", body = {
        a.when(a.get(target, "guarded"), {
            a.amend("target", a.get(target, "guardian")),
        }),
    } },
    { name = "Prevent", phase = "before", on = "Damage", body = {
        a.amend("amount", a.max(0, a.sub(amount, a.get(target, "prevention")))),
    } },
    { name = "RememberLoss", phase = "after", on = "HPLost", body = {
        a.invoke("Accumulate", target, amount),
    } },
}

return function(entities)
    return {
        fields = {
            {"hp", "int", 10}, {"lost", "int", 0}, {"guarded", "bool", false},
            {"guardian", "ref", 1}, {"prevention", "int", 0},
        },
        entities = entities,
        definitions = {
            damage, echo, memory("Accumulate", "lost"),
            {kind = "fact", name = "HPLost", params = "target:ref amount:int"},
            {kind = "fact", name = "DamageDealt", params = "target:ref amount:int"},
        },
        rules = rules,
    }
end
