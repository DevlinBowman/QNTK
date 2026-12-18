-- The next eligible participant answers for a suspended owner. Losing authority
-- must not change ownership, trigger order or a pending decision on restore.
local engine=require("lua.strata")
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local define=S.Participants.define
for _,seats in ipairs({{},{2,2},{1,0},{2.5},{[2]=1}}) do
    assert(not pcall(define,"Pilot",{seats=seats}))
end
local pilots=define("Pilot",{
    seats={3,1,2},eligible=function(seat) return a.get(seat,"enabled") end,
})
local all=S.Selection.define("All",{items=pilots,chooser=a.actor()})
local available=S.Selection.define("Available",{items=pilots.eligible,chooser=a.actor()})
local filter=S.Selection.filter("Active",pilots.eligible)
assert(not pcall(S.Selection.define,"Wrong",{items=pilots.from,chooser=a.actor()}))
local owner=a.get(a.ref(4),"owner")
local spec=S.compose({
    entities={{id=1},{id=2},{id=3},{id=4,owner=1}},
    fields={{"enabled","bool",true},{"owner","ref",3}},
    definitions={
        D.command("Suspend","seat:ref",{a.set(a.arg("seat"),"enabled",false)}),
        D.command("Consult","",{
            a.let("delegate",pilots.next(owner)),
            a.let("vote",a.prompt("vote",a.var("delegate"),0,1)),
            a.emit("Voted",owner,a.var("delegate"),a.var("vote")),
        }),
        D.fact("Voted","owner:ref delegate:ref vote:int"),
    },
},pilots,all,available,filter:build())
local s=engine.open(arg[1],spec)
local p=s:record("Participants","Pilot")
local function order(name,...)
    return table.concat(s:query_items(1,name,{...}),",")
end
assert(order(p.members)=="3,1,2" and order(p.from,1)=="1,2,3")
assert(s:query(1,p.next,{2})==3 and s:query(1,p.canAct,{4})==0)
assert(not pcall(order,p.from,4))
assert(s:submit(3,"Suspend",{1}) and s:query(1,p.member,{1})==1)
assert(s:query(1,p.canAct,{1})==0 and order(p.eligible)=="3,2")
assert(order("All.candidates")=="3,1,2" and order("Available.candidates")=="3,2")
assert(order(filter.items.name)=="3,2")
assert(order(p.from,1)=="1,2,3" and s:query(1,p.next,{1})==2)
assert(s:submit(3,"Consult",{}) and not s:pending(1) and s:pending(2))
s=s:restore(s:save())
assert(not s:answer(3,s:pending(2),1) and #s:events("Voted")==0)
assert(s:answer(2,s:pending(2),1) and #s:events("Voted")==1)
assert(s:get(4,"owner")==1 and s:save()==s:replay():save())
assert(s:submit(3,"Suspend",{2}) and s:query(1,p.next,{3})==3)
assert(s:submit(3,"Suspend",{3}) and order(p.eligible)=="")
local before=s:save()
assert(not s:submit(3,"Consult",{}) and s:save()==before)
