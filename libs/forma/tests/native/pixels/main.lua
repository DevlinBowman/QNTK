-- Sample actual LÖVE targets at two densities. All images and input
-- originate inside this check. No screenshots or user data are accessed.
local g=love.graphics
local function sprite(F,dpi)
    local data=love.image.newImageData(8,4)
    data:mapPixel(function(x,y)
        if x<4 then return 1,0,0,1 end
        return 0,1,0,1
    end)
    local image=g.newImage(data)
    image:setFilter("nearest","nearest")
    local assets=F.assets {name="synthetic"}
    local sheet=assets:sheet("actor",{image={native=image},frames={width=4,height=4,count=2,
        regions={{x=0,y=0,w=4,h=4},{x=4,y=0,w=3,h=4,offset_x=1}}}})
    local ui=F.new {resources=F.resources {graphics=g}}
    local visit=ui:mount(F.pixel_sprite {source=sheet,width=10,height=10,frame=2})
    local canvas=g.newCanvas(10,10,{dpiscale=dpi})
    g.setCanvas(canvas)
    g.clear(0,0,0,0)
    ui:draw()
    g.setCanvas()
    local pixels=canvas:newImageData()
    local width=dpi==1 and 2 or 5
    local start=dpi==1 and 3 or 5
    for x=0,10*dpi-1 do
        local _,green,_,alpha=pixels:getPixel(x,5*dpi)
        if x>=start and x<start+3*width then assert(green>.99 and alpha>.99)
        else assert(alpha==0) end
    end
    visit:set("flip_x",true)
    g.setCanvas(canvas)
    g.clear(0,0,0,0)
    ui:draw()
    g.setCanvas()
    assert(select(2,canvas:newImageData():getPixel(dpi,5*dpi))>.99)
    ui:unmount()
    image:release()
    canvas:release()
end

local function board(F)
    local scene=require("examples.forma.lantern_court.scene").new(F,480,240)
    local canvas=g.newCanvas(480,240,{dpiscale=1})
    g.setCanvas(canvas)
    g.clear(0,0,0,0)
    scene:draw()
    g.setCanvas()
    local pixels=canvas:newImageData()
    assert(select(4,pixels:getPixel(0,0))==0 and select(4,pixels:getPixel(250,174))>.99)
    for y=160,190,2 do
        for x=90,270,2 do
            local a,b,c=pixels:getPixel(x,y)
            local r,s,t=pixels:getPixel(x+1,y+1)
            assert(a==r and b==s and c==t,"filtered floor texel")
        end
    end
    assert(#scene.pointer.items==30 and not scene.pointer:pick(0,0))
    scene:point(240,120,true)
    scene:update(2.4)
    g.setCanvas(canvas)
    scene:draw()
    g.setCanvas()
    assert(scene.ui:stats().bakes==1)
    scene.ui:unmount()
    canvas:release()
end
local function verify()
    local root=love.filesystem.getSource().."/../../../"
    package.path=root.."?.lua;"..root.."../../?.lua;"..package.path
    local F=require("forma")
    sprite(F,1)
    sprite(F,2)
    board(F)
end
function love.load()
    local ok,reason=xpcall(verify,debug.traceback)
    g.setCanvas()
    print(ok and "PASS pixel grid 1x/2x, trimmed mirroring, nearest arena, pointer, highlight and actor" or reason)
    love.event.quit(ok and 0 or 1)
end
