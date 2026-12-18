-- Keep the initial presentation at a whole-number zoom.
function love.conf(t)
    t.window.width,t.window.height=960,540
    t.window.resizable=true
    t.window.title="Lantern Court   •   Click to move   •   P changes palette"
    t.modules.audio=false
end
