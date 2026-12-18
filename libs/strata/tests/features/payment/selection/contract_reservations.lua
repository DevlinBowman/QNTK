-- Check runtime counts in both native projections against full enumeration.
-- An empty allocation succeeds without offering any item.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local assignments=require("tests.contracts.assignments")
local fixture=require("tests.contracts.pools")
local pools=fixture.pools
local game={fields=fixture.fields,entities=fixture.entities}
local function pool(name) return a.get(a.arg(name),"members") end
local params="taken:ref first:ref n:int second:ref m:int"
local demands={{items=pool("first"),count=a.arg("n")},{items=pool("second"),count=a.arg("m")}}
game.definitions={
    fixture.setup,
    D.query("Possible",params,"bool",a.selection_options(pool("taken"),demands,true)),
    D.query("Options",params,"list",a.selection_options(pool("taken"),demands)),
}
local s=require("lua.strata").open(arg[1],game)
assert(s:submit(1,"Setup",{}))
local before=s:save()
local function compare(taken,i,n,j,m)
    local args={taken,i,n,j,m}
    local tree=assignments(pools[taken],{items=pools[i],count=n},{items=pools[j],count=m})
    C.equal("reservation possible",s:query(1,"Possible",args),tree and 1 or 0,args)
    C.list("reservation options",s:query_items(1,"Options",args),tree and tree.choices or {},args)
end
for _,taken in ipairs({1,3}) do
    for i=1,16 do for j=1,16 do
        for n=0,3 do for m=0,3 do compare(taken,i,n,j,m) end end
    end end
end
compare(1,16,-1,16,1)
compare(1,16,1,16,2147483647)
C.unchanged("reservation isolation",s,before)
