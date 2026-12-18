-- Measure generated grid placement checks with a large live population and a half-blocked projection.
local S=require("lua.strata")
local L=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local grid=L.Space.grid("Layout",{width=1000,height=1000})
local pack=L.Zone.define("Pack",{grid=grid})
local entities={}
for i=1,100000 do entities[i]={id=i} end
local game=L.compose({entities=entities,definitions={
    D.command("Place","item:ref x:int y:int",{
        a.invoke("Pack.add",a.actor(),a.arg("item"),a.arg("x"),a.arg("y")),
    }),
    D.command("Move","x:int y:int",{
        a.invoke("Pack.move",a.actor(),a.ref(2),a.arg("x"),a.arg("y")),
    }),
}},grid,pack)
local s=S.open(arg[1],game)
assert(s:submit(1,"Place",{2,1000,1000}))
local rows={}
for i=1,1024 do
    local x,y=1+(i-1)%32,1+math.floor((i-1)/32)
    if i%2==0 then assert(s:submit(1,"Place",{1000+i,x,y})) end
    rows[i]={query="Pack.move.allowed",args={1,2,x,y}}
end

local function sample(cold)
    local times={}
    for run=1,21 do
        if cold then s:clear_lookups() end
        local start=os.clock()
        local mask=s:viability(1,rows)
        times[run]=(os.clock()-start)*1000
        for i=1,#rows do assert(mask[i]==(i%2==1) and not mask.invalid[i]) end
    end
    table.sort(times)
    return times[11],times[20]
end
collectgarbage()
local cold,p95=sample(true)
local warm,tail=sample(false)
local results=s:probe(1,rows)
local stats=s:lookup_stats()
assert(stats.evaluated==1024 and stats.reused==22*1024)
for i=2,1024,2 do assert(results[i].reason=="Pack.occupied") end
print(("1024 proposals, cold median/p95 %.4f/%.4f ms, warm %.4f/%.4f ms, %d reused")
    :format(cold,p95,warm,tail,stats.reused))
assert(s:submit(1,"Move",{1,1}))
assert(s:probe(1,{rows[1]})[1].reason=="Pack.occupied")
assert(s:lookup_stats().evaluated==1)
