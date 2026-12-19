-- Verify package discovery without the SDK root on the search path.
-- Public aliases must resolve to the owning libraries without starting a host.
local Q = require("qntk")
assert(Q == require("qntk"))
for _, name in ipairs({"lua.strata", "lua.standard", "porta", "forma", "memoria", "qntk.application.love"}) do
    assert(not package.loaded[name], "eager dependency: "..name)
end
assert(Q.Std == require("lua.standard"))
assert(Q.Std.Move == Q.Std.Space.movement.move)
assert(Q.Grid == Q.Std.MatchGrid and Q.Offset == Q.Std.Offset)
assert(not package.loaded["lua.strata"],"authoring loaded the native host")
assert(Q.Action == require("lua.standard").Action)
assert(Q.Rule == require("lua.standard").Rule)
assert(Q.strata == require("lua.strata"))
assert(require("strata") == Q.strata and Q.strata.Std == Q.Std)
assert(Q.porta == require("porta"))
assert(Q.forma == require("forma"))
assert(Q.memoria == require("memoria"))
assert(not package.loaded["qntk.application.love"] and not rawget(_G, "love"))
print("QNTK package discovery and lazy loading passed")
