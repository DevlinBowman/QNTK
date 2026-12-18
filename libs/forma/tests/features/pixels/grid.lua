-- Check device-pixel parity with Quali menus while exercising nested
-- transforms and distinct resource ownership in standalone Forma.
local F=require("forma")
local g=require("tests.support.graphics.surfaces")()
local pixels=F.pixels
local fit=require("forma.standard.assets.fit")
g.dpi=2
local x,y,s=fit.rect("contain",8,8,13,13,.5,.5,true,g)
assert(x==.5 and y==.5 and s==1.5)
g.translate(.25,.125)
local u,v=pixels.origin(0,0,g)
assert(u==.25 and v==-.125)
g.scale(.5,.5)
assert(pixels.multiple(1.8,g)==1)
local canvas={getDPIScale=function() return 3 end}
local host={getCanvas=function() return canvas end,getDPIScale=function() return 1 end}
assert(pixels.snap(.34,host)==1/3 and pixels.multiple(.8,host)==2/3)
local catalog=F.assets{name="crisp"}
local image=catalog:image("frame",{path="sheet",pixel=true})
local sheet=catalog:sheet("run",{image=image,frames={width=48,height=48,count=9}})
local ui=F.new {resources=F.resources{graphics=g}}
ui:mount(F.pixel_sprite {source=sheet,frame=3,width=80,height=80})
ui:draw()
assert(g.images[1].min=="nearest" and g.images[1].mag=="nearest")
assert(g.regions[1].x==96)
ui:unmount()
local create=g.newCanvas
local min,mag
function g.newCanvas(...)
    local canvas=create(...)
    function canvas:setFilter(a,b) min,mag=a,b end
    return canvas
end
ui:mount(F.pixel_bake(F.meter{}))
ui:draw()
ui:draw()
assert(min=="nearest" and mag=="nearest")
