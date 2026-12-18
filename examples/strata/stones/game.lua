-- Build a two-player rulebook in which the marker determines who moves and who wins.
local a = require("lua.author")
local D = require("lua.standard.definition")

local first, second, tableId = 1, 2, 3
local board = a.ref(tableId)
local remaining = a.get(board, "stones")
local finished = a.eq(remaining, 0)
local holding = a.eq(a.actor(), a.get(board, "marker"))

local function take(limit)
    local amount = a.arg("amount")
    local left = a.var("left")
    return D.command("Take", "amount:int", {
        a.guard(a.negate(finished), "game over"),
        a.guard(holding, "wrong turn"),
        a.guard(a.lt(0, amount), "take at least one", "amount"),
        a.guard(a.negate(a.lt(limit, amount)), "over limit", "amount"),
        a.guard(a.negate(a.lt(remaining, amount)), "too few stones", "amount"),
        a.let("left", a.sub(remaining, amount)),
        a.set(board, "stones", left),
        a.when(a.lt(0, left), {
            a.set(board, "marker", a.get(a.actor(), "opponent")),
        }),
        a.emit("Taken", a.actor(), amount, left),
    }, "int", left)
end

local function positiveInteger(n)
    return type(n) == "number" and n >= 1 and n <= 2147483647 and n % 1 == 0
end

return function(settings)
    assert(positiveInteger(settings.pile), "expected a positive pile size")
    assert(positiveInteger(settings.limit), "expected a positive take limit")
    return {
        entities = {
            {id=first, opponent=second},
            {id=second, opponent=first},
            {id=tableId, stones=settings.pile},
        },
        fields = {
            {"stones", "int", 0},
            {"marker", "ref", first},
            {"opponent", "ref", first},
        },
        definitions = {
            D.query("Remaining", "", "int", remaining),
            D.query("Finished", "", "bool", finished),
            D.query("Won", "", "bool", a.both(finished, holding)),
            D.fact("Taken", "player:ref amount:int left:int"),
            take(settings.limit),
        },
    }
end
