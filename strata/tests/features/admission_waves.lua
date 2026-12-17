-- A dispatcher publishes three requests. Admitting the first trips an alarm,
-- which must be cleared before the next delivery can reserve capacity.
local S=require("lua.standard")
local T=S.Timing
local a=require("lua.author")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local root=a.ref(1)
local function channel(event,fast,deliver)
    local profile=T.define{activation=T.Event,execution=fast and T.Immediate or T.Queued,
        interruption=fast and T.Exclusive or T.Open,ordering=T.Stable}
    local listener={event=event,name="Listen."..event,family="Sensor",subject=root,
        members=function() return a.list(root) end,controller=function() return root end,
        key=function() return 1 end,arguments=function() return {a.arg("n"),a.anchor()} end}
    return {profile=profile,admission=not fast,listeners={listener},fact=event.."Captured",params="n:int cause:event",
        deliver=function(read,receipt) return deliver(read("n"),read("cause"),receipt,profile) end}
end

local function game(limit)
    local book={
        entities={{id=1},{id=2}},fields={{"closed","bool",false},{"ready","bool",false}},
        routes={D.route("Sensor",1,"Enabled")},
        definitions={
            D.query("Source","work:event","event",T.capture(a.arg("work"))),
            D.query("Enabled","","bool",true),D.fact("Load","n:int"),D.fact("Ship","n:int"),
            D.fact("Alarm","n:int"),D.fact("Handled","n:int cause:event"),
            D.command("Begin","",{a.together({a.emit("Load",1),a.emit("Load",2),a.emit("Ship",3)})}),
            D.procedure("Deliver","n:int",{}),
            D.command("Retry","capture:event",{T.lapse(a.arg("capture"))}),
            D.interrupt("Override","",{a.set(root,"ready",true)}),
        },
    }
    local function admit(n,cause,receipt,profile)
        return {
            a.emit("Handled",n,cause),
            a.when(a.eq(n,4),{T.lapse(receipt)}),
            a.when(a.lt(n,4),{T.admit(profile,{
                proc="Deliver",controller=root,args={n},activation=cause,capture=receipt,
                queued={
                    a.when(a.eq(n,1),{a.emit("Load",4),a.emit("Alarm",5)}),
                    a.when(a.eq(n,2),{a.guard(a.get(root,"ready"),"alarm still outstanding")}),
                },
            })}),
        }
    end
    local function urgent(n,cause)
        return {
            a.emit("Handled",n,cause),
            a.when(a.eq(n,5),{a.emit("Alarm",6)}),
            a.when(a.eq(n,6),{
                a.let("response",a.prompt("reset",a.ref(2),0,1)),
                a.set(root,"closed",a.eq(a.var("response"),0)),
                a.set(root,"ready",true),
            }),
        }
    end
    local dispatch=T.events("Dispatch",book,{scope=root,limit=limit,active=a.negate(a.get(root,"closed")),
        channels={channel("Load",false,admit),channel("Alarm",true,urgent),channel("Ship",false,admit)}})
    return D.compose(book,T.library{},dispatch)
end

local function verify(s,order)
    local rows=s:events("Handled")
    assert(#rows==#order)
    for i,n in ipairs(order) do
        local args=s:entry(s:position(rows[i])).args
        assert(args[1]==n and s:entry(s:position(args[2])).args[1]==n)
    end
    assert(s:save()==s:replay():save())
end

local s=engine.open(arg[1],game(4))
assert(s:submit(1,"Begin",{}))
verify(s,{1,5,6})
local first,second,extra=unpack(s:events("LoadCaptured"))
local ship=s:events("ShipCaptured")[1]
local function inspect(session,receipt)
    return T.inspectCapture(session,1,receipt)
end
local load=inspect(s,first)
assert(load.status=="admitted" and load.cause==s:events("Load")[1])
assert(s:query(1,"Timing.capture",{load.work})==first)
assert(inspect(s,second).status=="captured" and inspect(s,ship).status=="captured")
local saved=s:save()
assert(not s:submit(1,"Override",{}) and not s:answer(1,s:pending(2),1) and saved==s:save())
local endNow=s:fork()
assert(endNow:answer(2,endNow:pending(2),0))
verify(endNow,{1,5,6})
for _,receipt in ipairs({second,extra,ship}) do
    assert(inspect(endNow,receipt).status=="stopped" and not inspect(endNow,receipt).work)
end
s=s:restore(saved)
assert(s:answer(2,s:pending(2),1))
verify(s,{1,5,6,2,3,4})
assert(inspect(s,extra).status=="lapsed" and not inspect(s,extra).work)
assert(inspect(s,second).status=="admitted" and inspect(s,ship).status=="admitted")
assert(s:query(1,"Source",{load.work})==first)
assert(s:query(1,"Source",{inspect(s,second).work})==second)
assert(s:query(1,"Source",{0})==0)
local completed=s:save()
local accepted,why=s:submit(1,"Retry",{extra})
assert(not accepted and why=="capture already claimed" and completed==s:save())
local limited=engine.open(arg[1],game(2))
local before=limited:save()
local ok,reason=limited:submit(1,"Begin",{})
assert(not ok and reason:find("stabilization budget exhausted",1,true) and before==limited:save())
