-- Define payment and compensation in an independent game. Only the latest payment can be returned.
local a = require("lua.author")
local buyer, seller, price = a.arg("buyer"), a.arg("seller"), a.arg("price")
local function balance(who) return a.get(who, "credits") end

local transfer = {
    kind = "procedure", name = "Transfer", params = "buyer:ref seller:ref price:int",
    body = {
        a.guard(a.negate(a.eq(buyer, seller)), "same party"),
        a.guard(a.lt(0, price), "invalid price"),
        a.guard(a.negate(a.lt(balance(buyer), price)), "insufficient credits"),
        a.set(buyer, "credits", a.sub(balance(buyer), price)),
        a.set(seller, "credits", a.add(balance(seller), price)),
        a.finish(),
    },
}

local pay = {
    kind = "command", name = "Pay", params = "seller:ref price:int",
    body = {
        a.invoke("Transfer", a.actor(), seller, price),
        a.set(a.actor(), "refunded", false),
        a.emit("Paid", a.actor(), seller, price),
        a.finish(),
    },
}

local payer = a.var("payer")
local reverse = {
    kind = "command", name = "ReversePreviousPayment", result = "int",
    body = {
        a.guard(a.seen("Paid"), "missing payment"),
        a.let("payer", a.last("Paid", "buyer")),
        a.guard(a.eq(payer, a.actor()), "only the payer may reverse"),
        a.guard(a.negate(a.get(payer, "refunded")), "already reversed"),
        a.invoke("Transfer", a.last("Paid", "seller"), payer, a.last("Paid", "price")),
        a.set(payer, "refunded", true),
        a.finish(balance(payer)),
    },
}

return {
    fields = {{"credits", "int", 0}, {"refunded", "bool", false}},
    entities = {{id = 1, credits = 50}, {id = 2}},
    definitions = {
        transfer, pay, reverse,
        {kind = "fact", name = "Paid", params = transfer.params},
        {kind = "command", name = "BalanceAfterPayment", result = "int",
            body = {a.finish(a.last_at("Paid", a.actor(), "credits"))}},
    },
}
