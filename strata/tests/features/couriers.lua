-- Three seats receive parcels. Only couriers on the map may answer the stack.
-- A successful handoff ends a visit before the score determines the winner.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local first,second,store=a.ref(1),a.ref(2),a.ref(3)
local defs=S.Definitions()
local map=defs:gridZone("Street",{cell="Stop",member="Courier",x="x",y="y"})
local shift=S.Presence.define("Shift",{present=map.field})
local players=S.Participants.define("Player",{seats={3,1,2},eligible=shift.present})
local marked=defs:field("parcel","bool",false)
local parcel=defs:concept("Parcel",{where=function(item) return a.get(item,marked) end})
local function zone(name)
    return defs:zone(name,{owner=players.member,accepts=parcel,exclusive="Location",visibility="self"})
end
local supply,bag,received=zone("Supply"),zone("Bag"),zone("Received")
local route=S.Relationship.define("Route",{from=map.member,to=map.member})
local deal=S.Prefabs.deal("Deal",{source=supply,destination=bag,recipients=players,perRecipient=2})
local clock=S.Time.clock{name="Day",subject=store,field="stage",sequence=true,stages={
    {name="setup"},{name="service"},{name="done"},
}}
local beat=clock.beat("service")
local dispatch=S.Allowance.define("Dispatch",{limit=1,beat=beat})
local stack=S.Prefabs.stack("Review",{participants=players,first=1,beat=beat})
local points=S.Resource.define("Score",{field=defs:field("deliveries","int",0)})
local finished=S.Condition.define("Finished",{where=function(read)
    return a.both(read(map.field),a.lt(0,read(points)))
end})
local cleanup=S.Settlement.define("ReturnHome",{
    scope=store,condition=finished,on={points},
    treatments={{name="Depart",where=function() return true end,
        apply=function(who) return {shift.despawn(who)} end}},
})
local victory=S.Prefabs.scoreVictory("Result",{players=players,score=points,threshold=1,on=cleanup})
local sender,to=a.arg("sender"),a.arg("to")
local choice=S.Selection.define("Package",{params="sender:ref",chooser=sender,items=bag.members(sender)})
local transfer=S.transfer("Handoff",bag,received)
local function eligible(who,target)
    return a.both(map.adjacent(who,target),route.contains(who,target))
end

local function book()
    local size={width=2,height=1}
    local entities={{id=1,x=1,y=1},{id=2,x=2,y=1},{id=3}}
    for id=4,9 do entities[id]={id=id,parcel=true} end
    S.Zone.populate(map,entities,size)
    return S.compose({entities=entities,seed=15,definitions={
        D.command("Send","to:ref",{
            a.guard(eligible(a.actor(),to),"no route"),
            dispatch.use(a.actor(),1,{stack.declare("Deliver",a.actor(),to)}),
        }),
        D.procedure("Deliver","sender:ref to:ref",{
            a.let("item",choice.select(sender)),
            a.guard(eligible(sender,to),"route closed"),
            transfer.invoke(sender,to,a.var("item")),
            route.detach(sender,to),a.discard(points.change(sender,1)),
        }),
        D.interrupt("Delegate","",{a.guard(a.eq(a.chooser(),a.actor()),"not chooser"),a.transfer(second)}),
        D.interrupt("Close","",{route.detach(first,second)}),
        D.interrupt("Reopen","",{route.attach(first,second)}),
        D.query("CanSend","","bool",a.both(stack.canDeclare(),a.lt(0,dispatch.available(a.actor())))),
        D.query("Pending","","event",stack.pending()),
        D.query("WasFinished","when:event","bool",finished.at(a.id(first),a.arg("when"))),
    }},defs:library(),players,map:build(size),shift,route,deal,dispatch,points,choice,transfer,cleanup)
end

local game=S.Match.install(book(),"Race",{
    clock=clock,pending=stack,terminal="done",result=victory,open={
        shift.spawn(first),shift.spawn(second),route.attach(first,second),
        a.each(a.lookup(marked,true),"item",{a.invoke(supply.add,store,a.var("item"))}),
        S.Zone.shuffle(supply,store),deal.distribute(store),clock.enter("service"),
    },
})
local s=engine.open(arg[1],game)
local function list(name,...) return table.concat(s:query_items(1,name,{...}),",") end
assert(not s:submit(1,"Send",{2}) and s:submit(1,"Race.start",{}))
assert(list(players.eligible.name)=="1,2" and list(players.members.name)=="3,1,2")
assert(#s:query_items(1,bag.members.name,{3})==2 and not s:project(2,1,bag.name))
assert(s:query(1,"CanSend",{})==1 and not s:submit(1,"Send",{3}))
assert(s:submit(1,"Send",{2}))
local work=S.Pending.items(s,1,stack)[1].work
assert(s:query(1,"Pending",{})==work and S.Match.inspect(s,2,"Race").holds.stack)
local before=s:save()
assert(not s:submit(3,stack.pass,{}) and s:save()==before)
assert(s:submit(2,stack.pass,{}) and s:query(1,"CanSend",{})==0)
assert(not s:submit(1,"Send",{2}) and s:submit(1,stack.pass,{}))
local offer=s:pending(1)
assert(#offer.choices==2 and not s:pending(2) and S.Match.inspect(s,1,"Race").state=="input")
local changed=s:fork()
assert(changed:submit(2,"Close",{}))
local saved=changed:save()
local ok,why=changed:answer(1,changed:pending(1),offer.choices[1])
assert(not ok and why=="route closed" and changed:save()==saved and #changed:events(choice.selected)==0)
assert(changed:submit(2,"Reopen",{}) and changed:answer(1,changed:pending(1),offer.choices[1]))
assert(changed:save()==changed:replay():save())
assert(s:submit(1,"Delegate",{}))
s=s:restore(s:save())
local item=offer.choices[2]
assert(not s:answer(1,s:pending(2),item) and s:answer(2,s:pending(2),item))
local result=S.Match.inspectResult(s,"Race")
assert(result.winner==1 and result.code==2 and list(players.eligible.name)=="2")
assert(s:query(1,received.contains.name,{2,item})==1 and s:work_of(s:events(choice.selected)[1])==work)
local earned=s:events(points.changed)[1]
assert(s:query(1,"WasFinished",{earned})==1 and s:query(1,"Finished",{1})==0)
assert(s:position(earned)<s:position(s:events(cleanup.settled)[1]))
assert(s:position(s:events(cleanup.settled)[1])<s:position(result.event))
assert(not s:submit(1,stack.pass,{}) and s:save()==s:replay():save())
