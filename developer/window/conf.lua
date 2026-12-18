-- Create the native window at its final position before loading Forma.
-- Keep the companion's filesystem identity separate from the game's.
function love.conf(t)
    t.identity = "qntk-developer"
    t.modules.audio = false
    t.modules.joystick = false
    t.modules.physics = false
    t.window.title = "QNTK · Developer tools"
    t.window.width,t.window.height = 448,768
    t.window.resizable = true
    t.window.minwidth,t.window.minheight = 448,400
    t.window.highdpi = true
    for _,value in ipairs(arg) do
        local x,y,display,height = value:match("^(%-?%d+),(%-?%d+),(%d+),(%d+)$")
        if x then
            t.window.x,t.window.y = tonumber(x),tonumber(y)
            t.window.display,t.window.height = tonumber(display),tonumber(height)
            return
        end
    end
end
