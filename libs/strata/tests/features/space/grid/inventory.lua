-- Prove a grid-backed zone, relationship and transfer share one set of checks and one journaled result.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local L=require("lua.standard")
local C=require("lua.standard.content")
local a=require("lua.author")
local book=dofile("../../examples/strata/inventory.lua")
local api=C.interface(book)
assert(api.Equip and api["Equip.allowed"] and api["Pack.at"] and not api["Pack.add"])
assert(not api["Pack.add.allowed"] and not api["Gear.attach"] and not api.PutBack)
local bad=C.install(book,{D.ability("Steal","",{a.invoke("Pack.remove",a.controller(),a.controller())})})
assert(not pcall(S.open,arg[1],bad))
local s=S.open(arg[1],book)
local function at(owner,x,y)
    return table.concat(s:query_items(1,"Pack.at",{owner,x,y}),",")
end
local function check(name,args,value) assert(s:query(1,name,args)==value,name) end
assert(s:record("Grid","Layout").width==1000 and s:record("Zone","Pack").grid=="Layout")
assert(s:record("Relationship","Gear").exclusive=="Location")
check("Layout.cell",{1000,1000},1000000)
check("Layout.x",{1000000},1000)
check("Layout.y",{1001},2)
check("Layout.adjacent",{1,1,2,2},0)
check("Layout.distance",{1,1,1000,1000},1998)
check("Layout.distance",{-2147483648,1,2147483647,1},-1)
assert(not pcall(L.Space.grid,"Huge",{width=65536,height=65536}))
assert(s:submit(1,"Store",{3,2,2}) and s:submit(2,"Store",{4,2,2}))
assert(at(1,2,2)=="3" and at(2,2,2)=="4" and at(1,0,1)=="")
assert(not s:project(2,1,"Pack.members") and s:project(1,1,"Pack.members"))
assert(s:submit(1,"Store",{5,3,2}))
assert(s:probe(2,{{query="Pack.move.allowed",args={1,3,7,7}}})[1].reason=="Pack.move.check.own.owner")
local saved=s:save()
local verdicts=s:probe(1,{
    {query="Pack.move.allowed",args={1,3,3,2}},
    {command="Rearrange",args={3,3,2}},
    {command="Rearrange",args={3,1,2147483647}},
    {command="Store",args={2,1,1}},
    {command="Wear",args={3}},
})
assert(verdicts[1].reason=="Pack.occupied" and verdicts[2].reason==verdicts[1].reason)
assert(verdicts[3].reason=="Pack.outside" and verdicts[4].reason=="Pack.add.check.member")
assert(verdicts[5].ok and saved==s:save() and at(1,2,2)=="3")
assert(s:submit(1,"Rearrange",{3,1000,1000}) and at(1,2,2)=="" and at(1,1000,1000)=="3")
assert(s:submit(1,"Wear",{3}) and at(1,1000,1000)=="")
check("Pack.cell",{3},0)
assert(not s:submit(2,"Store",{3,1,1}) and not s:submit(1,"Wear",{5}))
assert(not s:submit(1,"Return",{3,3,2}) and s:query_items(1,"Gear.owners",{3})[1]==1)
local departure=s:events("Pack.left")[1]
local arrival=s:events("Gear.attached")[1]
local context=s:context(departure)
assert(context.chain~=0 and context.action~=0 and context.count==2)
assert(s:group_member(context.publication,2)==arrival and s:context(arrival).action==context.action)
local due=s:fork()
assert(due:submit(2,"EndRound",{}) and due:query(1,"Loan.remaining",{3})==1)
due=due:restore(due:save())
assert(due:submit(2,"EndRound",{}) and due:query(1,"Vault.contains",{1,3})==1)
assert(#due:query_items(1,"Gear.owners",{3})==0 and due:save()==due:replay():save())
s=s:restore(s:save())
assert(s:submit(1,"Return",{3,2,2}) and at(1,2,2)=="3")
check("Loan.remaining",{3},0)
assert(table.concat(s:query_items(1,"Pack.members",{1}),",")=="5,3")
assert(s:submit(1,"Store",{6,4,2}) and s:save()==s:replay():save())
local rows=s:probe(1,{{query="Pack.add.allowed",args={1,4,5,5}}})
assert(rows[1].reason=="Pack.add.check.available")

-- Multiple origins can point at the same member unless a rulebook requests an exclusive group.
local links=L.Relationship.define("Knows",{capacity=1})
local function link(verb)
    return D.command(verb,"member:ref",{a.invoke("Knows."..verb,a.actor(),a.arg("member"))})
end
local graph=L.compose({entities={{id=1},{id=2},{id=3}},definitions={link("attach"),link("detach")}},
    links,L.Space.grid("Map",{width=3,height=3,adjacency="diagonal"}))
s=S.open(arg[1],graph)
check("Map.adjacent",{1,1,2,2},1)
assert(s:submit(2,"attach",{3}) and s:submit(1,"attach",{3}))
assert(table.concat(s:query_items(1,"Knows.owners",{3}),",")=="1,2")
assert(not s:submit(1,"attach",{3}) and not s:submit(1,"attach",{2}))
assert(s:submit(2,"detach",{3}) and #s:query_items(1,"Knows.owners",{3})==1)

-- Transfer between two instances of the same zone without writing the cell twice.
local space=L.Space.grid("Shelves",{width=2,height=1})
local bin=L.Zone.define("Bin",{grid=space})
local pass=L.transfer("Pass",bin,bin)
local setup=L.compose({entities={{id=1},{id=2},{id=3},{id=4}},definitions={
    D.command("Stock","",{
        a.invoke("Bin.add",a.ref(2),a.ref(3),1,1),a.invoke("Bin.add",a.ref(1),a.ref(4),1,1),
    }),
    D.command("Give","x:int",{a.invoke("Pass",a.ref(2),a.ref(1),a.ref(3),a.arg("x"),1)}),
}},space,bin,pass)
s=S.open(arg[1],setup)
assert(s:submit(1,"Stock",{}))
assert(not s:submit(1,"Give",{1}) and s:submit(1,"Give",{2}))
assert(s:query_items(1,"Bin.at",{1,2,1})[1]==3 and #s:query_items(1,"Bin.at",{2,1,1})==0)
assert(s:save()==s:replay():save())
