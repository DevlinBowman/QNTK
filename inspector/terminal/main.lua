-- Run the terminal Inspector on the launcher-selected game and release its
-- isolated match on normal exit or a terminal error.
local Console = require("inspector.terminal.console")
local name = arg[1]
arg[0], arg[1] = "main.lua", nil
local source = require("inspector.terminal.runtime")()
local model = require("inspector.terminal.model").new(source, name)
local view = require("inspector.terminal.view")
local key = require("inspector.terminal.keys")

local function draw(w, h, write)
    view.draw(model, w, h, write)
end

local function run()
    if not Console.interactive() then
        local page = model.page
        print(name .. "  /  " .. page.title)
        for i = 1, page.count do
            local row = page:at(i)
            print(row.label, row.value)
        end
        return
    end
    Console.run(draw, function(code) return key(model, code) end)
end

local ok, why = xpcall(run, debug.traceback)
model:close()
if not ok then error(why, 0) end
if model.reload then os.exit(75) end
