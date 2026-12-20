-- Exercise a conditional ability against real round history. Only the
-- losses belonging to this invocation fund the gain after all choices.
local S = require("strata").Std
local a = S.Author
local If = a.when -- This builder emits the engine's "if" instruction.
local rules = S.Definitions()
local Player = rules:participants("Player", {seats = {1, 2, 3, 4}})
local you = a.controller()
local Opponent = rules:concept("Opponent", {
    extends = Player,
    where = function(player) return a.negate(a.eq(you, player)) end,
})

local Attack = S.Symbol("Fact", "Attack", {subject = "attacker"})
local Round = S.Period("BeginRound", "EndRound")
local eligible = S.All(Opponent, S.Did(Attack, Round.this))
local Life = S.DefineQuantity("Life")
local LifeLost = S.Symbol("Fact", "LifeLost", {subject = "player"})

local function loss()
    local player = a.arg("player")
    local amount = a.arg("amount")
    local applied = a.var("applied")

    return S.Procedure("LoseLife", "player:ref amount:int", {
        a.let("applied", Life.change(player, a.sub(0, amount))),
        If(a.lt(applied, 0), {a.emit(LifeLost, player, a.sub(0, applied))}),
    })
end

local function drain()
    local opponents = a.var("opponents")
    local player = a.var("player")
    local leader = a.var("leader")
    local maximum = a.var("maximum")
    local others = a.filter(opponents, "player", a.negate(a.eq(player, leader)))

    -- Freeze every tie before the first loss can change anyone's rank.
    return S.AsAction(S.Procedure("Drain", "", {
        a.let("opponents", S.Filter(Opponent)),
        a.let("maximum", 0),
        a.each(opponents, "player", {
            a.assign("maximum", a.max(maximum, Life.value(player))),
        }),
        a.let("leaders", a.filter(opponents, "player", a.eq(Life.value(player), maximum))),
        a.each(a.var("leaders"), "leader", {
            a.let("other", a.choose("AnotherOpponent", you, others)),
            a.invoke("LoseLife", leader, 3),
            a.invoke("LoseLife", a.var("other"), 2),
        }),
    }), true)
end

local function ability()
    local lost = S.ContentMeasure(a.invoke("Drain"), LifeLost)
    return S.Ability("Reward", "", {
        If(a.invoke("EachOpponentAttacked"), {
            a.let("lost", lost),
            a.invoke("GainLife", a.var("lost")),
        }),
        a.invoke("Continue"),
    })
end

return function(totals, shields, sideEffect)
    local entities = {}
    for id, total in ipairs(totals) do
        entities[id] = {id = id, Life = total, shield = shields and shields[id] or 0}
    end

    local amount = a.arg("amount")
    local shield = a.get(a.arg("subject"), "shield")
    local setup = {
        entities = entities,
        fields = {{"shield", "int", 0}},
        definitions = {
            S.Fact("BeginRound", ""),
            S.Fact("EndRound", ""),
            S.Fact(Attack, "attacker:ref"),
            S.Fact("Continued", ""),
            S.Context(S.Fact(LifeLost, "player:ref amount:int"), {
                player = {role = "subject"},
                amount = {role = "quantity"},
            }),
            S.Command("Begin", "", {a.emit("BeginRound")}),
            S.Command("End", "", {a.emit("EndRound")}),
            S.Command("Strike", "", {a.emit(Attack, a.actor())}),
            S.Command("Play", "", {a.queue(a.actor(), "Reward")}),
            S.Command("Resolve", "", {a.resolve()}),
            S.Export(S.Query("EachOpponentAttacked", "", "bool", eligible)),
            loss(),
            drain(),
            S.AsAction(S.Procedure("GainLife", "amount:int", {
                a.discard(Life.change(you, amount)),
            }), true),
            S.Export(S.Procedure("Continue", "", {a.emit("Continued")})),
        },
        rules = {
            S.EventRule("before", "PreventLoss", "Life.change", {
                If(a.lt(amount, 0), {a.amend("amount", a.min(0, a.add(amount, shield)))}),
            }),
        },
    }

    if sideEffect then
        local penalty = S.Procedure("SeparatePenalty", "", {a.invoke("LoseLife", a.ref(4), 1)})
        table.insert(setup.definitions, S.AsAction(penalty))
        table.insert(setup.rules, S.EventRule("after", "ReactToLoss", LifeLost, {
            If(a.eq(a.arg("player"), a.ref(2)), {a.invoke("SeparatePenalty")}),
        }))
    end

    local graph = S.Catalog()
    rules:declare(graph)
    local book = S.Compose(setup, rules:library(), Life)
    return graph:compile(S.ContentInstall(book, ability()))
end
