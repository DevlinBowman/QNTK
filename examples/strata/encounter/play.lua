-- Walk the public journal from the original target to an automatic reaction and a later historical call.
local here = arg[0]:match("^(.*/)") or "./"
local strata = here.."../../../libs/strata/"
package.path = strata.."?.lua;"..strata.."?/init.lua;"..package.path
local Session = require("lua.strata")
local encounter = dofile(here.."game.lua")
local match = Session.open(arg[1], encounter({
    {id = 1}, {id = 2, guarded = true, guardian = 3}, {id = 3, hp = 5, prevention = 2},
}))

local function detail(row)
    if row.kind == "recall" then
        local key = row.member ~= "" and row.member or "result"
        return ("from #%d  %s = %d"):format(row.reference, key, row.after)
    end
    if row.kind == "write" or row.kind == "amend" then
        local key = row.kind == "write" and ("entity " .. row.subject) or row.member
        return ("%s  %d -> %d"):format(key, row.before, row.after)
    end
    local args = #row.args > 0 and "(" .. table.concat(row.args, ", ") .. ")" or ""
    if row.kind == "finish" then return args .. " returned " .. row.after end
    return args
end

local branch = match:fork()
assert(branch:submit(1, "Damage", {2, 6}) == 4)
print(("Preview    Guardian HP %d    Live HP %d"):format(branch:get(3, "hp"), match:get(3, "hp")))
assert(match:submit(1, "Damage", {2, 6}) == 4)
assert(match:submit(1, "Echo", {}) == 2)
print(" ID  Parent   Kind      Name            Details")
for i = 1, match:size() do
    local row = match:entry(i)
    print(("%3d  %6d   %-8s  %-14s  %s"):format(i, row.parent, row.kind, row.name, detail(row)))
end
print(("Guardian lost %d HP in total. Original target lost %d."):format(match:get(3, "lost"), match:get(2, "lost")))
