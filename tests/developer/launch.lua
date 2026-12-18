-- Exercise the actual development entry point without starting a window.
-- Replace only the child process with a paired in-memory test endpoint.
local Q = require("qntk")
require("tests.screen")
local Process = require("developer.connection.process")
local Channel = require("developer.connection.channel")
local peer,started,stopped
function Process.start(args)
    assert(args.source:match("/developer/window$"))
    local channel,fd = Channel.pair()
    peer = assert(Channel.open(fd))
    assert(peer:send {op="ready"})
    started = (started or 0)+1
    return {channel=channel}
end
function Process.running() return true end
function Process.stop(child)
    child.channel:close()
    peer:close()
    stopped = (stopped or 0)+1
end
love.window = {
    getPosition=function() return 15,40,1 end,
    getDesktopDimensions=function() return 1920,1080 end,
}
love.graphics.getWidth=function() return 1000 end
love.keyboard={isDown=function(key) return key=="lalt" end}
local app = require("game")
app.save = nil
local screen,match
local open = Q.match
function Q.match(...)
    match = assert(open(...))
    return match
end
local mount = Q.screen
function Q.screen(...)
    screen = mount(...)
    return screen
end
Q.run {game=app,screen=require("ui.screen")}
love.load()
love.update(.01)
love.draw()
assert(peer:poll()[1].revision==0)
-- LÖVE delivers clicks against the last drawn frame, before the next update.
love.focus(false)
love.update(.25)
love.draw()
local list = assert(peer:poll()[1].live)
assert(list.tab=="motions" and list.rows[1].label=="Rejected drop" and list.rows[1].value=="Rebound · 64")
love.focus(true)
love.mousepressed(404,556,1)
love.mousereleased(404,556,1)
assert(not screen.input.move.selected)
local state = assert(peer:poll()[1])
assert(state.state.tree.children.landing.fields.height.value==6)
require("tests.developer.inspection")(screen,match,peer,state)
require("tests.developer.loop")(screen,match,peer,state)
require("tests.developer.inspection")(screen,match,peer,state,true)
love.keypressed("f1")
love.update(1)
assert(not screen.input.flight)
love.keypressed("f1")
assert(peer:poll()[1].preview=="ready")
assert(peer:send {revision=state.revision,op="set",path="landing.height",value=12})
love.update(.01)
assert(peer:poll()[1].state.tree.children.landing.fields.height.value==12)
love.keypressed("f1")
love.keypressed("f1")
assert(peer:poll()[1].state.tree.children.landing.fields.height.value==12)
assert(peer:send {revision=state.revision,op="loop"})
love.update(0)
assert(peer:poll()[1].preview=="looping" and screen.input.flight)
assert(match:play(match.routes[1]))
love.update(.01)
assert(peer:poll()[1].preview=="idle" and not screen.input.flight)
require("tests.developer.inspection")(screen,match,peer,state,"strata")
peer:close()
love.update(.01)
love.draw()
love.quit()
assert(started==3 and stopped==3)
print("Dev launcher passed: pick, hot edit, toggle, peer exit and game shutdown")
