-- Support existing games that put the checkout root on their Lua path.
-- The package owns the public API and dependency discovery.
local root = assert(debug.getinfo(1,"S").source:match("^@(.-)qntk%.lua$"))
return assert(loadfile(root.."qntk/qntk.lua"))() --[[@as QNTK|table]]
