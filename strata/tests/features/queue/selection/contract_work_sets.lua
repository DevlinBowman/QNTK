-- A whole-set receipt freezes the original order even when consuming
-- items edits the queue. Forced input only removes a singleton prompt.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local Q=S.Selection
local one=a.ref(1)
local sweep=Q.define("Sweep",{kind="work",mode="all",
    requires={a.guard(a.eq(a.actor(),one),"wrong reviewer")},
    onSelected=function(_,item) return {a.cancel_at(item)} end})
local audit=Q.define("Audit",{kind="work",mode="all",order="oldest"})
local forced=Q.define("Review",{kind="work",chooser=one,forced=true})
local game=S.compose({
    entities={{id=1},{id=2}},definitions={
        D.procedure("Task","",{}),
        D.command("Push","",{},"event",a.enqueue(a.actor(),"Task")),
        D.command("Copy","job:event",{},"event",a.copy_at(a.arg("job"))),
        D.command("Drain","",{},"int",a.count(sweep.select())),
        D.command("Inspect","",{},"int",a.count(audit.select())),
        D.command("Pick","",{},"event",forced.select()),
    },
},sweep,audit,forced)
local s=require("lua.strata").open(arg[1],game)
local function check(session,command,name,expected)
    local receipt=name..".selected"
    C.equal("returned cardinality",assert(session:submit(1,command,{})),#expected)
    local header,id=C.only(session,receipt)
    C.equal("frozen cardinality",header.count,#expected)
    local events=session:events(receipt..".member")
    C.equal("member count",#events,#expected)
    for i,event in ipairs(events) do
        local row=session:inputsAt(event,receipt..".member")
        C.equal("owning selection",row.selection,id)
        C.equal("snapshot order",row.selected,expected[i])
    end
    C.recover(session)
end
check(s:fork(),"Drain","Sweep",{})
local first=assert(s:submit(2,"Push",{}))
local single=s:fork()
C.equal("forced job",assert(single:submit(1,"Pick",{})),first)
C.equal("forced receipt",C.only(single,"Review.selected").selected,first)
C.recover(single)
local second=assert(s:submit(1,"Push",{}))
local third=assert(s:submit(2,"Copy",{first}))
local many=s:fork()
assert(many:submit(1,"Pick",{}))
many=C.recover(many)
local offer=many:pending(1)
C.list("job offer",offer.choices,{third,second,first})
C.equal("middle job",assert(many:answer(1,offer,second)),second)
C.recover(many)
check(s,"Inspect","Audit",{first,second,third})
C.command(s,2,"Drain",{},"wrong reviewer")
check(s,"Drain","Sweep",{third,second,first})
for _,id in ipairs({first,second,third}) do
    C.equal("consumed snapshot",s:work_state(id).status,"cancelled")
end
