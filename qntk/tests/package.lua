-- Verify package discovery without the SDK root on the search path.
-- Public aliases must resolve to the owning libraries without starting a host.
local Q = require("qntk")
assert(Q == require("qntk"))
for _, name in ipairs({"lua.strata", "lua.standard", "porta", "forma", "memoria", "qntk.application.love"}) do
    assert(not package.loaded[name], "eager dependency: "..name)
end
assert(Q.Action == require("lua.standard").Action)
assert(Q.Rule == require("lua.standard").Rule)
assert(Q.strata == require("lua.strata"))
assert(Q.porta == require("porta"))
assert(Q.forma == require("forma"))
assert(Q.memoria == require("memoria"))
assert(not package.loaded["qntk.application.love"] and not rawget(_G, "love"))
print("QNTK package discovery and lazy loading passed")
