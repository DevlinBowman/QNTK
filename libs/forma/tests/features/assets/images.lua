-- Verify anchored scaling, border parsing, run allocation, reuse and release
-- without a GPU or file-backed image.
local F=require("forma")
local fit=require("forma.standard.assets.fit")
local x,y,s=fit.rect("cover",40,20,20,20,.25,.5)
assert(x==-5 and y==0 and s==1)
assert(select(3,fit.rect("contain",40,20,110,80,0,0,true))==2)
local g=require("tests.support.graphics.surfaces")()
local catalog=F.assets {name="test"}
local image=catalog:image("texture",{path="test"})
local ui=F.new {resources=F.resources {graphics=g}}
local patch=ui:mount(F.ninepatch {source=image,insets={4,5,6,7},width=100,height=40})
ui:draw()
assert(#g.regions==9 and g.regions[5].w==422 and g.regions[5].h==36)
patch:set("width",6)
ui:draw()
assert(#g.regions==9 and #g.samples==15)
ui:unmount()
assert(#g.freed==10)
local marks=F.patch_marks {getDimensions=function() return 432,48 end,
    getPixel=function(_,u,v) return 0,0,0,(u==4 or u==12 or v==8) and 1 or 0 end}
local node=ui:mount(F.ninepatch {source=image,insets=marks})
ui:draw()
assert(node:bounds().width==430 and #g.regions==24)
ui:mount(F.image {source=image,fit="tile",width=500,height=60,opacity=.5})
ui:draw()
assert(#g.samples==34 and g.samples[34].alpha==.5)
