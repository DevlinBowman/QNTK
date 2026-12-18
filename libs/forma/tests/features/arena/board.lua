-- Import a translated trapezoid mesh and compare local anchors and hits
-- with a generated board at two presentation scales.
local F=require("forma")
local layout=require("tests.support.arena_projection")
local board=F.grid.arena {layout=layout}
local free=F.grid.arena {width=240,height=120,rows=5,columns=6,top_width=.75,top_depth=.55}
local function near(a,b) assert(math.abs(a-b)<1e-7) end
for _,s in ipairs(layout.spots) do
    local spot=board:spot(s.x,s.y)
    for i,value in ipairs(free:spot(s.x,s.y).polygon) do near(spot.polygon[i],value) end
    assert(board:pick(s.center_x-12,s.center_y-24)==spot)
    for _,edge in ipairs({"up","right","down","left"}) do
        local x,y=board:anchor(s.x,s.y,edge)
        local a=s.anchors[edge]
        near(x+12,a.x)
        near(y+24,a.y)
    end
end
local g=require("tests.support.graphics.text").graphics()
local palette={a={0,1,0},b={1,1,0}}
local mark=F.pixelart {palette=palette,rows={"a","b"}}
local ui=F.new()
local view=ui:mount(board:view {width=480,height=300,layers={
    F.bake(board:paint {palette=palette,fill="a",border="b",pitch=2}),
    board:paint {palette=palette,fill="b",cells={{x=2,y=3}}},
    board:pieces {{x=2,y=3,body=F.part("marker",mark{})}},
}})
local function check(scale,dy)
    ui:draw()
    local pointer=F.pointer(ui,"arena")
    pointer:refresh()
    assert(#pointer.items==30)
    local x,y=board:anchor(2,3)
    local m=view:part("marker"):bounds("presented")
    near(m.x+m.width/2,x*scale)
    near(m.y+m.height,y*scale+dy)
    for i=0,240,4 do
        for j=0,120,3 do
            local p=layout.pick(i+.25,j+.25)
            local key=p and p.x..":"..p.y
            local u,v=(i+.25)*scale,(j+.25)*scale+dy
            assert(key==pointer:pick(u,v) and key==ui:hit(u,v,"arena"))
        end
    end
end
check(2,30)
view:set("width",240)
check(1,90)
local odd=F.grid.arena {rows=1,columns=1,width=40,height=21}
local art=odd:paint {fill="a",pitch=3,palette=palette}
local calls=require("tests.support.graphics.recorder")()
love.graphics=calls
ui:mount(art)
ui:draw()
assert(calls.calls[1].x==0 and calls.calls[1].width==40)
