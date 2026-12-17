-- Vehicles borrow instruments from pilots. Distinguish ownership, custody,
-- independent inspection rights and the binding captured by a private recall.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local objects=S.Definitions()
local owner=objects:field("owner","ref",1)
local pilot=objects:field("pilot","ref",1)
local user=objects:field("user","ref",1)
assert(not pcall(objects.relation,objects,"Invalid",{field=user,where=function() return true end}))
local function kind(name)
    local flag=objects:field(name.."Flag","bool",false)
    return objects:concept(name,{where=function(item) return a.get(item,flag) end})
end
local person,vehicle,tool=kind("Person"),kind("Vehicle"),kind("Tool")
local owns=objects:relation("Owns",{from=person,to=tool,field=owner})
local rights=S.Relationship.define("Inspect",{from=person,to=tool})
local rack=objects:zone("Rack",{owner=person,accepts=tool,capacity=2,visibility="self"})
local storage=objects:zone("Storage",{owner=person,accepts=tool,exclusive=rack.exclusive})
local calibrated=objects:field("calibrated","bool",false)
local mount=S.Attachment.define("Mount",{
    unbound=8,container={zone=rack,owner=owner},move={},
    requires={{"vehicle",vehicle(a.arg("host"))}},
    attach={writes=function(c) return {a.set(c.member,calibrated,true)} end},
    follow={{field=user,from=pilot,release=owner}},
})
assert(not pcall(mount.assign,a.ref(3),owner,a.ref(1)))
assert(not pcall(S.Attachment.define,"Ambiguous",{unbound=8,container={zone=rack},order=function() end}))
assert(not pcall(S.Attachment.define,"NoSource",{unbound=8,container={zone=rack,transfer=true}}))
local item,host=a.arg("member"),a.arg("host")
local function change(name,op)
    return D.command(name,"member:ref host:ref",{
        a.guard(a.eq(a.actor(),a.get(item,user)),"wrong user"),op(item,host),
    })
end
local recall={
    a.let("tools",mount.members(host)),a.let("captured",a.cursor()),
    a.may("approved",a.prompt("confirm",a.actor(),1,1),{
        mount.releaseAt(a.var("tools"),a.var("captured")),
    }),
}
local filter=S.Selection.filter
local pilots=S.Symbols.define("Query","Pilots",{result=person})
local people=filter("People",pilots)
local storedTools=filter("StoredTools",people,{via=storage})
local ownedTools=filter("OwnedTools",owns)
local rackedTools=filter("RackedTools",rack)
assert(not pcall(filter,"BadRelation",storedTools,{via=owns}))
local spec=S.compose({
    entities={{id=1,PersonFlag=true},{id=2,PersonFlag=true},{id=3,VehicleFlag=true},
        {id=4,VehicleFlag=true},{id=5,VehicleFlag=true,owner=2,pilot=2},
        {id=6,ToolFlag=true},{id=7,ToolFlag=true},{id=8},{id=9,ToolFlag=true}},
    definitions={
        D.query(pilots,"","list",a.list(a.ref(1),a.ref(2))),
        change("Fit",mount.attach),change("Transfer",mount.move),
        D.command("Store","member:ref",{a.invoke(storage.add,a.actor(),item)}),
        D.command("Remove","member:ref",{mount.detach(item)}),
        D.command("Recall","host:ref",recall),
        D.interrupt("Rebind","member:ref host:ref",{mount.detach(item),mount.attach(item,host)}),
        D.command("Pilot","host:ref pilot:ref",{
            mount.assign(host,pilot,a.arg("pilot")),a.emit("Reassigned",host),
        }),
        D.fact("Reassigned","host:ref"),
        D.command("Grant","member:ref",{rights.attach(a.actor(),item)}),
        D.command("Revoke","member:ref",{rights.detach(a.actor(),item)}),
        D.query("CanGrant","member:ref","bool",rights.allowed.attach(a.actor(),item)),
        D.query("CanFit","member:ref host:ref","bool",mount.allowed.attach(item,host)),
    },
    rules={D.rule("after","CheckPilot","Reassigned",{
        a.each(mount.members(host),"part",{
            a.guard(a.eq(a.get(a.var("part"),user),a.get(host,pilot)),"stale pilot"),
        }),
    })},
},objects:library(),rights,mount,storedTools:build(),ownedTools:build(),rackedTools:build())
local s=require("lua.strata").open(arg[1],spec)
local stored=s:fork()
assert(stored:submit(1,"Store",{9}))
assert(stored:query(1,storedTools.matches.name,{9})==1)
assert(s:query(1,storedTools.matches.name,{9})==0)
assert(stored:find(storage,9)[1]==1)
assert(stored:query(1,"CanFit",{9,3})==0 and not stored:submit(1,"Fit",{9,3}))
local function list(key,...) return table.concat(s:query_items(1,key,{...}),",") end
assert(list(ownedTools.items.name,1,1)=="6,7,9")
assert(s:query(1,ownedTools.matches.name,{1,1,9})==1)
assert(list(owns.members.name,1)=="6,7,9" and list(owns.members.name,8)=="")
assert(s:query(1,"Owns",{1,3})==0 and s:query(1,"Owns",{1,7})==1)
assert(s:query(1,"CanGrant",{3})==0 and not s:submit(1,"Grant",{3}))
assert(s:submit(1,"Grant",{6}) and s:submit(2,"Grant",{6}))
assert(list(rights.owners.name,6)=="1,2" and list(rights.members.name,1)=="6")
assert(s:submit(1,"Revoke",{6}) and list(rights.owners.name,6)=="2")
local r=s:record("Attachment","Mount")
assert(r.container.zone=="Rack" and r.follow[1].from=="pilot")
assert(s:query(1,r.origin,{6})==6 and s:submit(1,"Fit",{7,3}) and s:submit(1,"Fit",{6,3}))
assert(list(rackedTools.items.name,1,1)=="7,6")
assert(s:query(1,rackedTools.matches.name,{1,1,7})==1)
assert(s:query(1,rackedTools.matches.name,{2,2,7})==0)
assert(list(r.members,3)=="7,6" and s:query(1,r.origin,{6})==3)
assert(s:project(1,1,rack.name) and not s:project(2,1,rack.name))
local before=s:save()
assert(s:query(1,"CanFit",{9,3})==0 and not s:submit(1,"Fit",{9,3}) and s:save()==before)
assert(s:submit(1,"Transfer",{7,4}) and list(rack.members.name,1)=="7,6")
assert(s:submit(1,"Transfer",{7,3}))
local former=s:events(r.move.event)[2]
assert(s:submit(1,"Pilot",{3,2}) and s:get(6,"user")==2 and s:get(7,"user")==2)
assert(not s:submit(1,"Transfer",{7,5}) and s:submit(2,"Transfer",{7,5}))
assert(list(r.membersAt,3,former)=="7,6" and s:query(1,r.originAt,{7,former})==3)
assert(s:query(1,r.origin,{7})==5 and list(rack.members.name,2)=="7")
assert(s:submit(2,"Remove",{7}) and s:get(7,"user")==1 and s:query(1,r.origin,{7})==7)
assert(s:submit(1,"Fit",{7,3}) and s:submit(1,"Recall",{3}) and not s:pending(2))
assert(s:submit(2,"Rebind",{7,3}))
s=s:restore(s:save())
assert(s:answer(1,s:pending(1),1) and list(r.members,3)=="7")
assert(s:get(6,"user")==1 and s:get(7,"user")==2 and s:save()==s:replay():save())
