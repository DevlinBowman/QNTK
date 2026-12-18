-- Verify simultaneous prompt and command publication, unbounded-menu fallback,
-- protected attempts and alternative prices against actual Strata endpoints.
local root = assert(arg[1], "supply Strata root")
package.path = root .. "/?.lua;" .. root .. "/?/init.lua;" .. package.path
local Porta = require("porta")
local engine = require("lua.strata")
local D = require("lua.standard.definition")
local a = require("lua.author")

local session = engine.open(assert(arg[2]), {
    entities = { { id = 1 } },
    definitions = {
        D.command("Start", "", {
            a.may("bid", a.prompt("amount", a.ref(1), 0, 100000), { a.emit("Bid", a.var("bid")) }),
        }),
        D.interrupt("Inspect", "", { a.emit("Checked") }),
        D.command("Try", "", { a.guard(false, "private") }),
        D.fact("Bid", "amount:int"), D.fact("Checked", ""),
    },
})
local function costs()
    return {
        { command = "Start", data = { member = "bid", method = "one" } },
        { command = "Start", data = { member = "bid", method = "two" } },
        { command = "Inspect" },
        { command = "Try", offer = true, direct = true, expand = function() return { { command = "Try" } } end },
    }
end
local host = Porta.create {
    game = { session = session, surface = { disclosure = "legal", candidates = costs } },
    players = { Porta.human() },
}
local client = host:client(1)
local first = client:page()
local bid, prices = first:actions()()
assert(prices[1] == bid and #prices == 2 and prices[2].data.method == "two")
local offered = first.rows[#first.rows]
assert(offered.more and offered.direct and offered.preview == false)
local child = assert(client:choices(offered)).routes[1]
assert(child.preview == false and not client:preview(child))
local result, reason = client:submit(offered)
assert(not result and reason == "unavailable" and session:revision() == 0)
assert(client:submit(prices[2]))
local page = client:page()
assert(page.range.min == 0 and page.range.max == 100000)
assert(#page.rows == 1 and page.rows[1].decline)
assert(page.state.routes[1].name == "Inspect" and page.state.request.name == "amount")
assert(not page:answer(100001))
assert(page:answer(0))
assert(#session:events("Bid") == 1)
assert(client:submit(client:actions()[1]))
assert(client:submit(client:decision().answers[1]))
assert(#session:events("Bid") == 1 and session:save() == session:replay():save())
host:close()
print("Strata grouping, protected attempts, simultaneous routes, range, decline and replay passed")
