-- Keep Relay checkpoints independent of other local games.
function love.conf(t)
    t.identity="qntk-relay"
    t.window.title="Relay · QNTK"
    t.window.width,t.window.height=640,500
    t.window.resizable=true
    t.modules.audio=false
end
