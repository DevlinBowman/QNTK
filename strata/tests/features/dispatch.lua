-- Prove typed invocation and event scheduling with an independent rulebook. No
-- registration order, suspended choice or removed binding can silently redirect a call.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local reactions=require("lua.standard.timing.reactions.dispatch")
local function effect(name,n)
    local owner=a.controller()
    return D.procedure(name,"subject:ref member:id cause:event",{
        a.set(owner,"total",a.add(a.mul(10,a.get(owner,"total")),n)),
    })
end

local function build()
    local trigger=reactions.on{
        name="Points",event="Signal",subject=a.arg("subject"),family="Rewards",order="controller",
        controller=function(x) return a.get(x,"owner") end,
        members=function(x) return a.lookup("bound",x) end,
        key=function(m) return a.get(m,"key") end,
        arguments=function(m,x,event) return {x,a.id(m),event} end,
    }
    return {
        fields={{"owner","ref",1},{"key","int",0},{"total","int",0},{"bound","ref",2}},
        entities={{id=1,owner=2},{id=2},{id=3,bound=1,key=11},{id=4,bound=1,key=22},{id=5,bound=1}},
        definitions={
            D.fact("Signal","subject:ref"),effect("First",1),effect("Second",2),
            D.command("SignalNow","",{a.emit("Signal",a.ref(1))}),
            D.command("Remove","",{a.retire(a.ref(4)),a.set(a.ref(1),"owner",a.ref(1))}),
            D.command("Next","",{a.resolve()}),
            D.query("Double","n:int","int",a.mul(a.arg("n"),2)),
            D.query("Triple","n:int","int",a.mul(a.arg("n"),3)),
            D.query("Read","key:int","int",a.dispatch("Weights",a.arg("key"),4)),
            D.command("BadKey","",{a.set(a.actor(),"total",6),a.discard(a.dispatch("Weights",-1,2))}),
        },
        routes={D.route("Rewards",22,"Second"),D.route("Rewards",11,"First"),
            D.route("Weights",1,"Double"),D.route("Weights",2,"Triple")},
        rules={trigger},
    }
end

local function invalid(row,extra)
    local book=build()
    if row then table.insert(book.routes,row) end
    if extra then table.insert(book.definitions,extra) end
    assert(not pcall(S.open,arg[1],book))
end
invalid(D.route("Rewards",11,"Second"))
invalid(D.route("Rewards",33,"Read"))
invalid(D.route("Weights",3,"Read"))
invalid(nil,D.query("Unsafe","","event",a.enqueue_by("Rewards",11,a.actor(),a.actor(),a.id(a.actor()),a.opening())))
invalid(nil,D.ability("Escalate","",{},"int",a.dispatch("Weights",1,2)))

local s=S.open(arg[1],build())
assert(s:query(1,"Read",{1})==8 and s:query(1,"Read",{2})==12)
local before=s:save()
assert(not s:submit(1,"BadKey",{}) and before==s:save())
assert(s:submit(1,"SignalNow",{}) and not s:pending(1))
s=s:restore(s:save())
local choice=assert(s:pending(2))
assert(#choice.choices==2 and s:answer(2,choice,4))
assert(s:submit(1,"Remove",{}))
assert(s:submit(1,"Next",{}) and s:submit(1,"Next",{}))
assert(s:get(2,"total")==12 and s:get(1,"total")==0)
local earned=s:entry(s:position(s:events("Second")[1]))
assert(earned.args[2]==4 and earned.args[3]==s:events("Signal")[1])
assert(s:save()==s:replay():save())
local changed=build()
changed.routes[1].definition="First"
assert(not pcall(s.restore,S.open(arg[1],changed),s:save()))
