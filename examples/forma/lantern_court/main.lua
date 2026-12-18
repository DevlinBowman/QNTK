-- The standalone demo owns window resizing and routes board coordinates
-- and keyboard input into the same scene used for native verification.
local root=love.filesystem.getSource().."/../../../"
package.path=root.."libs/forma/?.lua;"..root.."?.lua;"..package.path
local Scene=require("examples.forma.lantern_court.scene")
local scene
function love.load()
    love.graphics.setBackgroundColor(.042,.062,.12)
    scene=Scene.new(require("forma"),love.graphics.getDimensions())
end
function love.resize(w,h)
    scene.root:set("width",w)
    scene.root:set("height",h)
end
function love.draw() scene:draw() end
function love.update(dt) scene:update(dt) end
function love.mousemoved(x,y) scene:point(x,y) end
function love.mousepressed(x,y,b) if b==1 then scene:point(x,y,true) end end
function love.keypressed(key) scene:key(key) end
