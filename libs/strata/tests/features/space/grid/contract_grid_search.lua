-- A conveyor gains an extra path inside a nested query. Its command search
-- must discover that path without being given a second set of displacements.
local Strata = require("strata")
local S = Strata.Std
local a,D = S.Author,S.Definitions()
local grid = S.Grid {width=5,height=3}
local sites = {}
grid:populate(sites)
local pair = "source:ref target:ref"
local source,target = grid.source,grid.target
local direction = D:field("direction","int",1)
local sign = a.get(source,direction)
local function orient(n) return a.mul(n,sign) end
local step = grid:offset({1,0},orient)
local bypass = S.CanAdvance(grid,{2,1},{orient=orient})
local extra = D:query("Bypass",pair,"bool",bypass)
local route = D:query("Route",pair,"bool",a.either(step,extra(source,target)))
local alternate = D:query("Alternate",pair,"bool",a.either(step,a.eq(target,a.ref(15))))
local reverse = D:query("Back",pair,"bool",route(target,source))
local send = S.Symbol("Action","Send")
local book = S.Compose({entities=sites,definitions={
    S.Command(send,pair,{
        a.guard(route(source,target),"unreachable"),
        a.set(source,direction,a.mul(-1,sign)),
    }),
    S.Command("Late",pair,{
        a.set(source,direction,-1),
        a.guard(route(source,target),"unreachable"),
    }),
}},grid,D:library())
local session = Strata.open(arg[1],book)
local spec = {orientation=sign}
local search = grid:search(book,send,spec)
local function check(s,expected)
    local cells = search(s,8,nil,s:get(8,"direction"))
    assert(table.concat(cells,",")==expected)
    for id=1,#sites do
        local admitted = s:query(1,route,{8,id})==1
        assert(admitted==(id==cells[1] or id==cells[2]))
    end
end
check(session,"9,15")
assert(session:submit(1,send,{8,15}))
check(session,"1,7")
check(session:replay(),"1,7")
check(session:restore(session:save()),"1,7")

-- Missing evidence widens the scan. Neither reversed arguments nor a
-- post-write guard can justify applying the original path at the source.
assert(#search(session,8)==15)
for _,op in ipairs({alternate,reverse,"Late"}) do
    assert(#grid:search(book,op,spec)(session,8,nil,-1)==15)
end
assert(not pcall(grid.search,grid,book,S.Symbol("Action","Send"),spec))
assert(not pcall(grid.search,grid,book,"Missing",spec))
assert(not pcall(grid.search,grid,book,send,{orient=sign}))
assert(not pcall(search,session,8,nil,0))

-- Rewriting a generated expression cannot leave the old bound in force.
local changed = grid:offset({1,0})
changed.inputs[1].inputs[2] = 2
local edited = S.Compose({definitions={S.Query("Edited",pair,"bool",changed)}},grid)
assert(#grid:search(edited,"Edited")(session,8)==15)

-- A before rule may admit a requested target outside the effective path.
local divert = S.EventRule("before","Divert",send,{a.amend("target",a.ref(9))})
local changedBook = S.Compose(book,{rules={divert}})
local changedSession = Strata.open(arg[1],changedBook)
assert(#grid:search(changedBook,send,spec)(changedSession,8,nil,1)==15)
assert(changedSession:submit(1,send,{8,1}))

-- A compiled source projection follows exactly the same bound and reads
-- direction from the session, including after a reversal.
local native = grid:search(book,send,{query="SendCells",orientation=sign})
local projection = Strata.open(arg[1],S.Compose(book,{definitions={native}}))
assert(table.concat(projection:query(1,"SendCells",{8}),",")=="9,15")
assert(projection:submit(1,send,{8,15}))
assert(table.concat(projection:query(1,"SendCells",{8}),",")=="1,7")
