-- Exercise a hot edit against the real, unmodified chess screen. The
-- headless fixture uses the same mounted controls and playback as the game.
local Q = require("qntk")
require("tests.screen")
for name in pairs(package.loaded) do
    assert(name~="developer" and not name:match("^developer%."),"game loaded "..name)
end
local Motion = require("developer.motion")
local match = assert(Q.match(require("game"),{library=arg[1],backend=Q.memoria.memory()}))
local screen = Q.screen(require("ui.screen")(match:controls()))
screen:draw()

local function square(x)
    local _,owner = screen.ui:hit(x,520,"action")
    return assert(owner)
end

local function drop()
    screen:pointer("mouse","mouse",1,"press",404,556)
    screen:point(324,556)
    screen:update(math.pi/6)
    screen:pointer("mouse","mouse",1,"release",324,556)
    local run = assert(screen.input.flight).run
    return run:explain().nodes[1].target
end

local function apex(piece)
    local duration = .12+.115+.34+.028*math.sqrt(80^2+8^2)/80+.05
    screen:update(duration)
    local height = 520-piece:presented("y")
    screen:update(.2)
    screen:draw()
    return height
end

local before,decision = match.session:save(),match.decision
local owner = square(360)
local listed = Motion.discover(screen.ui)
assert(#listed==64 and listed[1].kind=="Rebound" and not listed[1].owner)
local name = listed[1].name
local original = owner:behavior(name)
local editor = assert(Motion.open(owner,name))
local tree = editor:inspect().tree.children
assert(tree.landing.fields.height.value==6 and tree.approach.fields.duration.value==.24)
assert(tree.impact.fields.amount.value==.22 and not tree.flight.fields.duration)
local inFlight = drop()
assert(editor:set("landing.height",12))
assert(apex(inFlight)==6)
assert(apex(drop())==12)
assert(square(280):behavior("rejected_drop")==original)
assert(not editor:set("flight.duration",.1))
assert(not editor:set("impact.amount",1))
assert(editor:set("impact.amount",.3))
assert(editor:set("approach.duration",.32))
local parts = owner:behavior("rejected_drop"):options()
assert(parts.impact:options().amount==.3 and parts.approach:options().duration==.32)
assert(editor:reset() and owner:behavior("rejected_drop")==original)
assert(apex(drop())==6)
assert(match.session:save()==before and match.decision==decision)
screen:close()
assert(not editor:set("landing.height",10))
match:close()
print("Developer chess passed: unchanged active drop, next bounce 6 -> 12 -> 6, unchanged match")
