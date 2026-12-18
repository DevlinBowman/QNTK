-- A veto may commit a void input or fail a void ability. Value returns,
-- observers and incomplete batches must never leave a partial treatment.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one=a.ref(1)
local mark=a.set(one,"mark",1)
local stop=a.invoke("Deny")
local ask=a.discard(a.prompt("level",one,0,1))
local game={entities={{id=1}},fields={{"mark","int",0}},definitions={
    D.procedure("Deny","",{mark,a.veto(a.id(one),"halt")}),
    D.export(D.procedure("Mark","",{mark})),
    D.export(D.procedure("StopEarly","",{a.finish_abilities()})),
    D.ability("Valued","",{a.invoke("Mark"),a.require_available(false,"failed value")},"int",2),
    D.ability("Complete","",{a.invoke("StopEarly"),a.invoke("Mark")},"int",9),
    D.command("Value","",{},"int",a.invoke("Valued")),
    D.command("Finish","",{},"int",a.invoke("Complete")),
    D.command("Watch","",{mark}),
    D.command("Blocked","",{a.batch({mark,a.guard(false,"batch denied")})}),
    D.command("Wait","",{ask}),
    D.interrupt("Nest","",{ask}),
    D.interrupt("Stop","",{stop}),
    D.command("Empty","",{a.stabilize(0,{mark},false)}),
},rules={D.rule("after","Observer","Watch",{stop})}}
local s=require("lua.strata").open(arg[1],game)
local function reject(game,command,reason)
    local before=game:save()
    local ok,why=game:submit(1,command,{})
    C.equal(command.." rejected",ok,nil)
    C.equal(command.." reason",why,reason)
    C.unchanged(command.." rollback",game,before)
end
reject(s,"Value","failed value")
reject(s,"Watch","halt")
reject(s,"Blocked","batch denied")
reject(s,"Empty","empty stabilization budget")
C.equal("no partial treatment",s:get(1,"mark"),0)
local value=s:fork()
C.equal("preserve return",assert(value:submit(1,"Finish",{})),9)
C.equal("preserve body",value:get(1,"mark"),1)
C.recover(value)
assert(s:submit(1,"Wait",{}))
local original=s:pending(1).id
local interrupt=s:fork()
local _,_,signal=interrupt:submit(1,"Stop",{})
C.equal("interrupt veto",signal.status,"vetoed")
C.equal("committed prevention",interrupt:get(1,"mark"),1)
C.equal("underlying request",interrupt:pending(1).id,original)
C.recover(interrupt)
local ids={original}
for depth=2,48 do
    assert(s:submit(1,"Nest",{}))
    ids[depth]=s:pending(1).id
end
s=C.recover(s)
reject(s,"Nest","cannot suspend here")
for depth=48,1,-1 do
    local q=s:pending(1)
    C.equal("resumption order",q.id,ids[depth])
    assert(s:answer(1,q,depth%2))
end
C.equal("fully resumed",s:pending(1),nil)
C.recover(s)
