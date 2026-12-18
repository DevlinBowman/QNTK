-- Translate LÖVE callbacks into explicit Forma host events. This demo
-- owns the window, input method activation and controller mapping.
local root=love.filesystem.getSource().."/../../../"
package.path=root.."libs/forma/?.lua;"..root.."?.lua;"..package.path
local F=require("forma")
local ui,input
function love.load()
    ui,input=require("examples.forma.switchboard.game")(F,love.graphics.getFont())
end
function love.draw()
    ui:draw()
    input.nav:indicator()
end
function love.update()
    local control=input:focused()
    local editing=control and control.editor~=nil or false
    if love.keyboard.hasTextInput()~=editing then love.keyboard.setTextInput(editing) end
end
function love.keypressed(key)
    local down=love.keyboard.isDown
    input:key(key,down("lgui","rgui","lctrl","rctrl"),down("lshift","rshift"))
end
function love.gamepadpressed(_,button) input:gamepad(button) end
function love.textinput(text) input:textinput(text) end
function love.textedited(text,start,length) input:textedited(text,start,length) end
function love.mousepressed(x,y,button) if button==1 then input:press(x,y) end end
function love.mousemoved(x,y) input:move(x,y) end
function love.mousereleased(x,y,button) if button==1 then input:release(x,y) end end
function love.focus(active) if not active then input:cancel() end end
