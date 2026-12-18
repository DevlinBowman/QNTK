-- A dock releases a berth once per stay. A returning ship earns a fresh
-- service allowance while a disposable probe retires after its departure.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local ship=a.ref(2)
local dock=S.Presence.define("Dock",{
    temporary=function(unit) return a.get(unit,"probe") end,
    enter=function(unit) return {a.set(unit,"supplied",true)} end,
    departed=function(unit,visit) return {a.emit("Sailed",unit,visit)} end,
    release=function(unit,visit)
        return {
            a.when(a.get(unit,"inspect"),{a.discard(a.prompt("inspection",a.ref(3),0,1))}),
            a.set(unit,"supplied",false),a.emit("Released",a.id(unit),visit),
        }
    end,
})
local service=S.Once.define("Service",{boundary=dock.current})
local probe=S.Creation.define("Launch",{
    copy=ship,model=1,initial=function() return {{"probe",true}} end,
    enter=function(c) return {dock.spawn(c.instance)} end,
})
local game=S.compose({
    entities={{id=1},{id=2},{id=3,["Dock.present"]=true}},
    fields={{"probe","bool",false},{"supplied","bool",false},{"inspect","bool",false}},
    definitions={
        D.fact("Sailed","unit:ref visit:event"),
        D.fact("Released","unit:id visit:event"),
        D.command("Initial","unit:ref",{dock.initial(a.arg("unit"),a.anchor())}),
        D.command("Arrive","",{dock.spawn(ship)}),
        D.command("Depart","",{dock.despawn(ship)}),
        D.command("Inspect","",{a.set(ship,"inspect",true),dock.despawn(ship)}),
        D.interrupt("Rush","",{dock.spawn(ship)}),
        D.command("BeginLeaving","",{dock.leave(ship)}),
        D.command("Release","visit:event",{dock.finish(ship,a.arg("visit"))}),
        D.command("Supply","",{
            a.guard(dock.present(ship),"absent"),
            a.let("ticket",a.invoke("Service.reserve",ship,a.anchor(),a.anchor())),
            a.invoke("Service.consume",ship,a.var("ticket")),
        }),
        D.command("SendProbe","",{a.let("probe",a.invoke("Launch")),dock.despawn(a.var("probe"))}),
    },
    rules={D.rule("after","Recall","Sailed",{
        a.when(a.eq(a.arg("unit"),ship),{
            a.when(a.eq(a.prompt("recall",a.ref(1),0,1),1),{dock.spawn(ship)}),
        }),
    })},
},S.Creation.library(),probe,dock,service)
local s=engine.open(arg[1],game)
local seeded=s:fork()
assert(not seeded:submit(1,"Initial",{2}) and seeded:submit(1,"Initial",{3}))
local entry=seeded:query(1,seeded:record("Presence","Dock").current,{3})
assert(entry~=0 and seeded:entry(seeded:position(entry)).name=="Initial")
local initial=seeded:save()
assert(not seeded:submit(1,"Initial",{3}) and seeded:save()==initial and seeded:replay():save()==initial)
local function visit() return s:query(1,s:record("Presence","Dock").current,{2}) end
assert(s:submit(1,"Arrive",{}) and not s:submit(1,"Arrive",{}))
local first=visit()
local paused=s:fork()
assert(paused:submit(1,"Inspect",{}) and paused:answer(1,paused:pending(1),0))
paused=paused:restore(paused:save())
local saved=paused:save()
local ok,reason=paused:submit(1,"Rush",{})
assert(not ok and reason=="release in progress" and saved==paused:save())
assert(paused:answer(3,paused:pending(3),1) and paused:submit(1,"Arrive",{}))
assert(paused:get(2,"supplied")==1 and paused:save()==paused:replay():save())
assert(first~=0 and s:submit(1,"Supply",{}) and not s:submit(1,"Supply",{}))
assert(s:submit(1,"Depart",{}) and visit()==0 and not s:pending(3))
s=s:restore(s:save())
assert(not s:answer(3,s:pending(1),1) and s:answer(1,s:pending(1),1))
local second=visit()
assert(second~=0 and second~=first and s:get(2,"supplied")==1)
assert(#s:events("Released")==1 and s:submit(1,"Supply",{}))
assert(s:submit(1,"BeginLeaving",{}) and s:submit(1,"Release",{first}))
assert(s:get(2,"Dock.closing")==second and #s:events("Released")==1)
assert(s:submit(1,"Release",{second}) and s:submit(1,"Release",{second}))
assert(#s:events("Released")==2 and s:get(2,"supplied")==0)
assert(s:submit(1,"SendProbe",{}))
local created=s:events("Creation.created")[1]
local id=s:entry(s:position(created)).args[1]
local history=S.Creation.inspect(s,1,id)
assert(history.receipt==created and history.retirement and #s:events("Released")==3)
assert(s:save()==s:replay():save())
