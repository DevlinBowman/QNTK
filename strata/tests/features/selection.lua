-- Check duplicate candidate handling, aggregate projections and exact selection after restoring a partial answer.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.collections")
local x,y,z=a.ref(1),a.ref(2),a.ref(3)
local pool=a.list(z,y,z,x)
local steps,result=C.select("take",x,pool,a.arg("n"))
steps[#steps+1]=a.set(x,"chosen",result)
local function positive(item) return a.lt(0,a.get(item,"power")) end
local spec={entities={{id=1},{id=2,power=3},{id=3,power=4}},
    fields={{"chosen","list",0},{"power","int",0}},definitions={
        D.command("Take","n:int",steps),
        C.query("Unique","",{items=pool,where=positive,reduce="distinct"}),
        C.query("Count","",{items=pool,where=positive,reduce="count"}),
        C.query("Power","",{items=a.get(x,"chosen"),reduce="sum",
            value=function(item) return a.get(item,"power") end}),
    }}
local s=S.open(arg[1],spec)
assert(s:query(1,"Count",{})==3 and table.concat(s:query_items(1,"Unique",{}),",")=="3,2")
local prior=s:save()
assert(not s:submit(1,"Take",{4}) and not s:submit(1,"Take",{-1}) and s:save()==prior)
assert(s:submit(1,"Take",{2}) and table.concat(s:pending(1).choices,",")=="3,2,1")
assert(s:answer(1,s:pending(1),2) and s:query(1,"Power",{})==0)
s=s:restore(s:save())
assert(not s:answer(1,s:pending(1),2) and s:answer(1,s:pending(1),3))
assert(s:query(1,"Power",{})==7 and table.concat(s:items(s:get(1,"chosen")),",")=="2,3")
assert(s:submit(1,"Take",{0}) and s:query(1,"Power",{})==0 and not s:pending(1))
assert(s:save()==s:replay():save())
