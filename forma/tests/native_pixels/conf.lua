-- Run one bounded graphics check without audio or controller access.
function love.conf(t)
    t.window.width,t.window.height=240,120
    t.window.title="Forma pixel and arena verification"
    t.modules.audio,t.modules.joystick=false,false
    t.console=true
end
