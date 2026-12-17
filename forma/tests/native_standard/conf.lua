-- Keep the graphics verification independent of audio and input devices.
function love.conf(t)
    t.window.width,t.window.height=240,120
    t.window.title="Forma standard controls verification"
    t.modules.audio,t.modules.joystick=false,false
    t.console=true
end
