-- Verify the standard library on an offscreen canvas in one self-exiting
-- LÖVE run. The host supplies synthetic coordinates and text only.
local g=love.graphics
local function controls(F)
    local ui,input,name,switches=require("examples.forma.switchboard.game")(F,g.getFont())
    ui:draw()
    assert(input:press(22,20))
    input:release(22,20)
    assert(input:textinput("Café"))
    input:key("left",false,true)
    assert(name.editor:selected()=="é")
    ui:draw()
    input.nav:indicator()
    local box=switches[2].root:bounds("presented")
    assert(input:press(box.x+4,box.y+4))
    input:release(box.x+4,box.y+4)
    ui:draw()
    assert(switches[1].value and switches[2].value and switches[3].value)
    ui:unmount()
end

local function artwork(F,canvas)
    local data=love.image.newImageData(6,6)
    data:mapPixel(function(x,y)
        if x==0 or x==5 or y==0 or y==5 then return 1,0,0,1 end
        return 0,1,0,1
    end)
    local image=g.newImage(data)
    image:setFilter("nearest","nearest")
    local src=F.assets {name="native"}:image("panel",{native=image})
    local ui=F.new {resources=F.resources {graphics=g}}
    local patch=F.ninepatch {source=src,insets={1,1,1,1},width=40,height=20}
    local root=ui:mount(F.scroll {width=40,height=12,scrollbar="none",patch})
    g.clear(0,0,0,0)
    ui:draw()
    g.setCanvas()
    local pixels=canvas:newImageData()
    assert(pixels:getPixel(0,0)>.98 and select(2,pixels:getPixel(10,10))>.98)
    assert(select(4,pixels:getPixel(10,13))==0)
    g.setCanvas(canvas)
    F.scroller(root):key("end")
    ui:draw()
    ui:mount(F.layer {body=patch,material=F.blur(1)})
    ui:draw()
    g.setCanvas()
    local softened=canvas:newImageData()
    local r=softened:getPixel(0,10)
    assert(r>.6 and r<.9,"missing blur")
    ui:unmount()
    image:release()
end

local function verify()
    local root=love.filesystem.getSource().."/../../../"
    package.path=root.."?.lua;"..root.."../../?.lua;"..package.path
    local F=require("forma")
    local canvas=g.newCanvas(400,160,{dpiscale=1})
    g.setCanvas(canvas)
    controls(F)
    artwork(F,canvas)
    canvas:release()
end
function love.load()
    local ok,message=xpcall(verify,debug.traceback)
    g.setCanvas()
    print(ok and "PASS native controls, UTF-8 selection, nine-patch, clipping and backdrop blur" or message)
    love.event.quit(ok and 0 or 1)
end
