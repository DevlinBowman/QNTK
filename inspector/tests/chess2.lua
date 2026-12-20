-- Drive the actual Inspector links from a possible capture through to a
-- completed capture and back to its declaration, without a window.
local Q = require("qntk")
local Source = require("inspector.strata.source")
local Browser = require("inspector.inspection.browser")
local game = require("desktop")
local B = require("ui.coordinates")
local C = require("chess")

local source = Source.new()
local options = {backend = Q.memoria.memory(), library = arg[1]}
local match = assert(source:open(Q.match, game, options))
local ui = match:controls()
local browser = Browser.new({layout = {match = ui}}, nil, source)
browser.tab = "strata"

local function page()
    for _ = 1, 16 do
        local report = browser:sample({nodes = {}}, {})
        assert(report.title ~= "Inspection unavailable", report.rows[1] and report.rows[1].value)
        if report.title ~= "Trace / Reading journal" then return report end
    end
    error("unfinished trace")
end

local function field(label)
    local report = page()
    for i, row in ipairs(report.rows) do
        if row.label == label then
            return row.value, {op = "browse", path = i, value = report.version, epoch = report.epoch}
        end
    end
    error("missing " .. label .. " in " .. report.title)
end

local function follow(...)
    for _, label in ipairs({...}) do
        local _, request = field(label)
        assert(browser:navigate(request))
    end
end

local function play(from, to)
    for _, route in ipairs(ui.routes) do
        if route.data.from == B.id(from) and route.data.to == B.id(to) then
            assert(ui:play(route))
            return
        end
    end
    error("unavailable move " .. from .. to)
end

follow("Definitions", "Move", "ApplyMove", "Attack", "Capture")
assert(field("Board.departed"):find("fact"))
local _, stale = field("History")
play("e2", "e4")
browser:navigate(stale)
assert(browser.tab == "strata")
play("d7", "d5")
play("e4", "d5")

local report = page()
assert(browser:navigate({op = "root", epoch = report.epoch}))
follow("Definitions", "Capture", "History")
local history = page()
assert(history.total == 1)
local capture = history.rows[1].label
assert(capture:find("finish Capture"))
follow(capture)
assert(browser.tab == "trace" and field("Definition") == C.Capture.name)
assert(field(C.Board.departed.name))
follow("Definition", "declaration")
assert(field("id") == C.Capture.id)
follow("Definition", C.Board.departed.name)
assert(field("declaration") == C.Board.departed.id)
follow("History")
assert(page().total == 4)

match:close()
local restored = assert(Q.match(game, options))
assert(#restored.session:events(C.Capture) == 1)
restored:close()
print("Chess2 Inspector passed")
