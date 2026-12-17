-- Conversions consume exactly the selected payload under lock. Validation
-- must examine staged bytes before the previous generation can be displaced.
local M = require("memoria")
local backend = M.memory()
local function store(format) return M.open {backend=backend,format=format} end
local old, new = store("v1"), store("v2")
local function read(take, size) return take(size) end
local function expect(code, value, issue) assert(not value and issue.code==code, tostring(issue)) end

assert(old:save("game","one"))
assert(old:save("game","two"))
local first,second = backend.files["game.a"],backend.files["game.b"]
local function unchanged()
    assert(backend.files["game.a"]==first and backend.files["game.b"]==second)
    assert(not backend.files["game.pending"] and old:load("game")=="two")
end

local function upgrade(take, size, write)
    expect("busy", old:save("game","race"))
    assert(take(1)=="t" and take(size-1)=="wo")
    assert(write("new"))
    return write(" value")
end
local options = {v1=upgrade,unknown=error}
expect("format", new:load_into("game", read, {other=error}))
expect("length", new:load_into("game", read, {v1=function(take, _, write) return write(take(1)) end}))
expect("callback", new:load_into("game", function() return nil,"bad conversion" end, options))
unchanged()
local function validate(take, size, from)
    assert(from=="v1" and backend.files["game.pending"])
    assert(backend.files["game.a"]==first and backend.files["game.b"]==second)
    return take(size)
end
local value, info = new:load_into("game", validate, options)
assert(value=="new value" and info.generation==3 and info.format=="v2")
assert(backend.files["game.b"]==second)
assert(new:load_into("game",read,{v1=error})==value)
expect("format", old:load("game"))
assert(new:save("game","next").generation==4)
