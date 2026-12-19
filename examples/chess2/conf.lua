-- Give this example its own save directory and a resizable desktop window.
function love.conf(t)
    t.identity = "qntk-chess2"
    t.window.title = "Chess2 · QNTK"
    t.window.width,t.window.height = 1000,720
    t.window.minwidth,t.window.minheight = 700,504
    t.window.resizable = true
    t.window.msaa = 4
    t.modules.audio = false
end
