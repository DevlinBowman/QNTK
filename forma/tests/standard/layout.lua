-- Check retained reallocation, proportional limits, wrapping and mixed tracks.
local F = require("forma")
local leaf = F.visual { draw = function() end }
local box = leaf { width = 30, height = 12 }
local function mount(body) return F.new():mount(body) end
local g = mount(F.grid { width=400,height=200,columns={100,F.fr(1),F.fr(2)},rows={F.auto,F.fr(1)},
    box,box,box,box })
assert(g:child(3):bounds().width == 200 and g:child(4):bounds().height == 188)
g:set("width",700)
assert(g:child(3):bounds().width == 400)
local row = mount(F.flex { width=200, tracks={{basis=F.fr(1),max=40},F.fr(1)},box,box })
assert(row:child(2):bounds().width == 160)
local wrap = mount(F.flex { width=65, gap=5, wrap=true,box,box,box })
assert(wrap:child(3):bounds().y == 17)
wrap:set("width",100)
assert(wrap:child(3):bounds().y == 0)
local col = mount(F.flex { direction="column",height=100,viewport_height=200,
    tracks={F.vh(10),F.percent(50),{basis=60,shrink=1,min=10}},box,box,box })
assert(col:child(3):bounds().height == 30 and col:child(2):bounds().y == 20)
local ui = F.new()
local flow = ui:mount(F.flex { width=80, justify="between", box,box })
assert(flow:child(2):bounds().x == 50)
flow:child(1):set("width",55)
assert(flow:child(2):bounds().x == 55)
local fixed=F.new()
local mixed=fixed:mount(F.grid {width=150,height=70,columns={F.fr(1),50},rows={F.fr(1)},
    F.scroll { F.column {box,box} },F.meter{} })
assert(mixed:child(1):bounds().width==100 and mixed:child(2):part("bar"):bounds().width==50)
local probes=fixed:stats().probes
mixed:child(1):set("offset",5)
mixed:child(1):bounds()
assert(fixed:stats().probes==probes)
