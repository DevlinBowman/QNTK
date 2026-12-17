-- Verify repeated identities, nested scopes, result reuse and typed event
-- selection without any game-specific vocabulary or custom action adapters.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.content")
local S=require("lua.strata")
local function action(name,params,steps,result,value)
    return D.export(D.scope(D.procedure(name,params,steps,result,value),"action"))
end

local who,n=a.arg("who"),a.arg("n")
local function book(event)
    local fields={person={role="subject"},units={role="quantity"}}
    local function fact(name) return D.context(D.fact(name,"person:ref units:int hidden:int"),fields) end
    return {entities={{id=1},{id=2}},fields={{"score","int",0}},definitions={
        fact("Sent"),fact("Returned"),D.context(D.fact("Flag","code:int"),{code={}}),
        action("Bonus","",{a.emit("Sent",a.ref(2),100,0)}),
        action("Ship","n:int",{
            a.invoke("Bonus"),
            a.when(a.lt(0,n),{a.together({
                a.emit(event,a.ref(1),n,8),a.emit(event,a.ref(2),7,9),a.emit(event,a.ref(1),6,0),
            })}),
        },"int",34),
        action("Pay","who:ref n:int",{
            a.set(who,"score",a.add(a.get(who,"score"),n)),a.emit("Flag",n),
        }),
        action("Notify","people:list",{
            a.each(a.arg("people"),"item",{a.emit("Notified",a.var("item"))}),
        }),
        D.fact("Notified","person:ref"),
        D.command("Start","n:int",{a.invoke("Do",a.actor(),n)}),
    }}
end

local ship=C.capture("shipment",a.invoke("Ship",n))
local all=ship:outcomes("Sent")
local save,filtered=all:where("box",function(box)
    return a.lt(4,box:field("units"))
end):bind("large")
local unique=ship:outcomes("Sent",{distinct="person"})

local function award(box)
    local subject=box:role("subject")
    local pay=C.capture("payment",a.invoke("Pay",subject,box:role("quantity")))
    return {pay:run(),pay:outcomes("Flag"):each("flag",function(flag)
        return {a.invoke("Pay",subject,flag:field("code"))}
    end)}
end

local function program(steps) return D.ability("Do","who:ref n:int",steps) end
local ability=program({
    ship:run(),save,
    a.discard(a.invoke("Ship",8)),
    a.invoke("Notify",filtered:refs("item",function(item) return item:role("subject") end)),
    unique:each("package",award),
    a.invoke("Pay",who,a.add(ship:result(),a.add(filtered:count(),all:count()))),
})
local game=C.install(book("Sent"),ability)
local s=S.open(arg[1],game)
assert(s:submit(1,"Start",{3}))
assert(s:get(1,"score")==34+2+3+6 and s:get(2,"score")==14)
assert(#s:events("Ship")==2 and #s:events("Sent")==8)
local notified=s:events("Notified")
assert(#notified==2 and s:entry(s:position(notified[1])).args[1]==2)
assert(s:entry(s:position(notified[2])).args[1]==1)
assert(s:submit(1,"Start",{0}))
assert(s:get(1,"score")==79 and s:get(2,"score")==14 and #s:events("Notified")==2)
assert(s:save()==s:replay():save())
assert(not pcall(C.install,book("Returned"),ability))
local function reject(expression,reason)
    local ok,why=pcall(C.install,book("Sent"),program({ship:run(),expression}))
    assert(not ok and tostring(why):find(reason,1,true),tostring(why))
end
reject(all:each("box",function(box) return {a.invoke("Pay",who,box:field("hidden"))} end),"no public field")
reject(a.discard(ship:outcomes("Sent",{distinct="hidden"}):count()),"no public field")
reject(a.discard(ship:outcomes("Flag"):count()),"no public consequence")
reject(a.discard(C.capture("bonus",a.invoke("Bonus")):result()),"no return value")
local raw=program({ship:run(),a.discard(a.outcomes("Sent",a.var("shipment")))})
assert(not pcall(S.open,arg[1],C.install(book("Sent"),raw)))
local wrong=C.capture("shipment",a.invoke("Bonus"))
local mixed=program({wrong:run(),a.discard(all:count())})
local other=S.open(arg[1],C.install(book("Sent"),mixed))
local before=other:save()
local ok,why=other:submit(1,"Start",{1})
assert(not ok and why=="expected completion of Ship" and other:save()==before,tostring(why))

-- A reaction receives a cause directly, without replaying its producer.
local received=C.occurrence("Sent",a.arg("cause"))
local reaction=D.ability("React","cause:event",{
    a.invoke("Pay",received:role("subject"),received:field("units")),
})
local function react(event)
    local game=book("Sent")
    game.definitions[#game.definitions]=D.command("Start","",{
        a.let("cause",a.publish(event,a.ref(2),4,7)),a.invoke("React",a.var("cause")),
    })
    return S.open(arg[1],C.install(game,reaction))
end
local valid=react("Sent")
assert(valid:submit(1,"Start",{}) and valid:get(2,"score")==4)
local invalid=react("Returned")
local prior=invalid:save()
local accepted,reason=invalid:submit(1,"Start",{})
assert(not accepted and reason=="expected occurrence of Sent" and invalid:save()==prior,tostring(reason))
reject(a.discard(received:field("hidden")),"no public field")
