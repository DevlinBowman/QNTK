-- A scanner sees along rows, columns or diagonals. Moving a screen changes
-- visibility without changing the scanner's pattern or rebuilding the grid.
local Strata = require("strata")
local S = Strata.Std
local a = S.Author
local definitions = S.Definitions()
local grid = S.MatchGrid {
    definitions=definitions, width=5, height=3, x="column", y="level",
    source=a.arg("origin"), target=a.arg("destination"),
    blocked=function(cell) return a.get(cell,"screen") end,
}
local diagonal = grid:between({-4,2})
local x,y = diagonal()
assert(x==-2 and y==1 and diagonal()==nil)
local vertical = grid:between({0,-2})
x,y = vertical()
assert(x==0 and y==-1 and vertical()==nil)
assert(grid:between({2,1})()==nil)
assert(not pcall(grid.between,grid,{0,0}))
assert(not pcall(grid.between,grid,{5,0}))
definitions:field("screen","bool",false)
assert(not pcall(grid.cell,grid,0,1))
assert(not pcall(grid.cell,grid,2,4))
assert(not pcall(grid.cell,grid,1,1,{rising=1}))
assert(not pcall(grid.cell,grid,1,1,{column=2}))

local graph = S.Catalog()
local Scanner = S.Thing(graph,"Scanner") {range=grid.patterns}
Scanner:defineAll {
    Axial={range=grid.orthogonal}, Diagonal={range=grid.diagonal},
    Omni={range={grid.orthogonal,grid.diagonal}},
}
local sees = grid:match {items=Scanner:items(),field="range",selector=a.arg("mode")}
local sites = {}
for y=1,grid.height do
    for x=1,grid.width do
        local id = #sites+1
        sites[id] = grid:cell(x,y,{id=id,screen=(id==7)})
    end
end
local book = graph:compile(S.Compose({entities=sites,definitions={
    S.Query("Visible","origin:ref destination:ref mode:int","bool",sees),
    S.Command("Shift","",{
        a.set(a.ref(7),"screen",false),a.set(a.ref(8),"screen",true),
    }),
}},definitions:library()))
local session = Strata.open(arg[1],book)
local function check(s,shifted)
    local function sees(scanner,from,to)
        return s:query(1,"Visible",{from,to,Scanner:code(scanner)})==1
    end
    assert(S.DescribeSymbol(s,grid.orthogonal.id) and S.DescribeSymbol(s,grid.diagonal.id))
    assert(sees(graph.Axial,1,5) and sees(graph.Axial,5,15))
    assert(not sees(graph.Diagonal,1,5) and not sees(graph.Axial,1,13))
    assert(sees(graph.Omni,1,7) and not sees(graph.Omni,1,14))
    assert(sees(graph.Diagonal,1,13)==shifted and sees(graph.Diagonal,13,1)==shifted)
    assert(sees(graph.Omni,3,11)==shifted and sees(graph.Diagonal,11,3)==shifted)
    assert(sees(graph.Axial,2,12)==shifted and sees(graph.Axial,3,13)~=shifted)
    assert(not sees(graph.Axial,6,10))
end
check(session,false)
local before = session:save()
assert(session:submit(1,"Shift",{}))
check(session,true)
check(session:restore(before),false)
check(session:restore(session:save()),true)
check(session:replay(),true)
