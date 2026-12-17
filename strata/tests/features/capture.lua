-- A routing rule can replace a ticket while its addressee is choosing.
-- Keep the prior claim for inspection without authorizing the replacement.
local S=require("lua.standard")
local T=S.Timing
local a=require("lua.author")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local root=a.ref(1)
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}
local book={
    entities={{id=1},{id=2}},
    routes={D.route("Receiver",1,"Enabled")},
    definitions={
        D.query("Enabled","","bool",true),D.fact("Signal",""),
        D.command("Start","",{a.emit("Signal")}),
        D.interrupt("Rewrite","",{a.rewrite("Route","Substitute")}),
        D.interrupt("Cancel","",{a.cancel()}),
        D.interrupt("Withdraw","",{a.withdraw(root)}),
        D.command("Abandon","",{a.cancel()}),
        D.command("Run","",{a.resolve()}),
        D.procedure("Route","targets:list",{}),
        D.procedure("Substitute","targets:list",{
            a.guard(a.eq(T.activation(a.work_of(a.anchor())),a.opening()),"inherited authority"),
            a.guard(a.eq(a.count(a.arg("targets")),0),"inherited late answer"),
        }),
    },
}
local function scheduler(deliver)
    local listener={event="Signal",family="Receiver",name="RouteOrder",subject=root,
        controller=function() return a.ref(2) end,members=function() return a.list(root) end,
        key=function() return 1 end,arguments=function(_,_,recipient,cause) return {recipient,cause} end}
    local channel={profile=profile,admission=true,fact="Ticket",listeners={listener},
        params="recipient:ref cause:event",deliver=deliver}
    local fragment=T.events("Dispatch",book,{scope=root,channels={channel}})
    return S.compose(book,T.library{},fragment)
end
local function game()
    return scheduler(function(read,receipt)
        return {T.admit(profile,{
            proc="Route",controller=read("recipient"),args={a.empty()},link=root,
            activation=read("cause"),capture=receipt,
            slots={{name="destination",items=function() return a.list(root,a.ref(2)) end}},
        })}
    end)
end
local base=engine.open(arg[1],game())
assert(base:submit(1,"Start",{}))
local capture=base:events("Ticket")[1]
local work=base:pending(2).work
local offered=T.inspectCapture(base,1,capture)
assert(offered.work==work and offered.status=="targeting")
assert(base:query(1,"Timing.activation",{work})==0)
local function reject(action,final)
    local s=base:fork()
    assert(s:submit(1,action,{}))
    s=s:restore(s:save())
    assert(s:answer(2,s:pending(2),1))
    local result=T.inspectCapture(s,1,capture)
    assert(result.status=="rejected",action.." yielded "..result.status)
    assert(result.work==work and result.claim==offered.claim and result.rejection)
    assert(s:query(1,"Timing.activation",{work})==0)
    if action=="Rewrite" then assert(s:submit(1,"Run",{})) end
    result=T.inspectCapture(s,1,capture)
    assert(result.status=="rejected" and result.progress.status==final)
    assert(s:save()==s:replay():save())
end
reject("Rewrite","resolved")
reject("Cancel","cancelled")
reject("Withdraw","withdrawn")
assert(base:answer(2,base:pending(2),1))
local done=T.inspectCapture(base,2,capture)
assert(done.status=="admitted" and done.work==work and done.cause==base:events("Signal")[1])
assert(base:submit(1,"Abandon",{}))
local cancelled=T.inspectCapture(base,1,capture)
assert(cancelled.status=="admitted" and cancelled.progress.status=="cancelled" and not cancelled.rejection)
assert(base:save()==base:replay():save())

local intercepted=game()
table.insert(intercepted.rules,D.rule("after","Drop","Timing.claimed",{a.cancel()}))
local stopped=engine.open(arg[1],intercepted)
assert(stopped:submit(1,"Start",{}))
local drop=T.inspectCapture(stopped,1,stopped:events("Ticket")[1])
assert(drop.status=="rejected" and drop.progress.status=="cancelled")
assert(not stopped:pending(2) and stopped:save()==stopped:replay():save())

local duplicate=engine.open(arg[1],scheduler(function(_,receipt)
    return {T.lapse(receipt),T.lapse(receipt)}
end))
local original=duplicate:save()
local valid,reason=duplicate:submit(1,"Start",{})
assert(not valid and reason=="capture already claimed" and duplicate:save()==original)

local broken=engine.open(arg[1],scheduler(function() return {} end))
local before=broken:save()
local ok,why=broken:submit(1,"Start",{})
assert(not ok and why=="missing capture disposition" and before==broken:save())

require("tests.support.channel")(arg[1])
