-- Keep the one-shot graphics check small and independent of audio and input devices.
function love.conf(t)
    t.window.title = "Forma graphics verification"
    t.window.width = 240
    t.window.height = 120
    t.modules.audio = false
    t.modules.joystick = false
    t.console = true
end
