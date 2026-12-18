-- Run only the Forma inspector in the child. The parent owns the game,
-- preset storage, selection lifetime and all changes to live attachments.
package.path = love.filesystem.getSource().."/../../?.lua;"..package.path
require("qntk")
local Channel = require("developer.connection.channel")
local Panel = require("developer.window.panel")
local panel,peer

function love.load(args)
    local fd = assert(tonumber(args[1]))
    assert(fd==3 or fd==4,"start through qntk dev")
    peer = assert(Channel.open(fd))
    love.graphics.setBackgroundColor(require("developer.window.theme").canvas)
    panel = Panel(love.graphics.getHeight(),function(record)
        if not peer:send(record) then love.event.quit() end
    end,love.graphics.getWidth())
    assert(peer:send {op="ready"})
end

function love.update()
    local views = peer:poll()
    if not views then love.event.quit(); return end
    for _,view in ipairs(views) do panel:receive(view) end
    local widget = panel.input:focused()
    local editing = widget and widget.editor~=nil or false
    if love.keyboard.hasTextInput()~=editing then love.keyboard.setTextInput(editing) end
end

function love.resize(w,h) if panel then panel:resize(w,h) end end
function love.draw()
    panel:draw()
    if love.window.hasMouseFocus() then panel:track(love.mouse.getPosition())
    else panel:track() end
end
function love.mousefocus(active) if panel and not active then panel:track() end end
function love.mousepressed(x,y,b) if b==1 then panel.input:press(x,y) end end
function love.mousereleased(x,y,b) if b==1 then panel.input:release(x,y) end end
function love.mousemoved(x,y) panel.input:move(x,y) end
function love.wheelmoved(_,delta)
    local x,y = love.mouse.getPosition()
    panel.input:wheel(x,y,delta)
end
function love.focus(active) if not active and panel then panel.input:cancel() end end
function love.keypressed(key)
    if key=="escape" and panel.view.picking then return panel:send("pick") end
    local down = love.keyboard.isDown
    panel.input:key(key,down("lgui","rgui","lctrl","rctrl"),down("lshift","rshift"))
end
function love.textinput(text) panel.input:textinput(text) end
function love.textedited(text,start,length) panel.input:textedited(text,start,length) end
function love.quit() if peer then peer:close() end end
