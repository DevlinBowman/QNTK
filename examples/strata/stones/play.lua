-- Drive one match with ordinary host calls and show how a refused move can be corrected.
local here = arg[0]:match("^(.*/)") or "./"
local strata = here.."../../../libs/strata/"
package.path = strata.."?.lua;"..strata.."?/init.lua;"..package.path
local Session = require("lua.strata")
local game = dofile(here.."game.lua")
local settings = {pile=5, limit=2}
local s = Session.open(assert(arg[1], "supply the Strata library path"), game(settings))

local function play(player, amount)
    local left, reason = s:submit(player, "Take", {amount})
    if left == nil then
        print(("Player %d: %s"):format(player, reason))
    else
        print(("Player %d took %d, %d left"):format(player, amount, left))
    end
    return left
end

assert(play(1, 2) == 3)
assert(play(1, 1) == nil)
assert(play(2, 2) == 1)
assert(play(1, 1) == 0)
assert(s:query(1, "Won", {}) == 1)
print("Player 1 wins.")
