-- Substitute a voter without changing the number of seats or the work.
-- A change during the final pass also requires a fresh round of agreement.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local board=a.ref(5)
local seats=S.Participants.define("Panel",{
    seats={1,2,3,4},eligible=function(id) return a.get(id,"active") end,
})
local cycle=S.Priority.define("Vote",{
    scope=board,first=1,participants=a.invoke("Panel.eligible"),
})
local function replace()
    return {a.set(a.ref(2),"active",false),a.set(a.ref(4),"active",true)}
end
local game=S.compose({
    entities={{id=1},{id=2},{id=3},{id=4,active=false},{id=5}},
    fields={{"active","bool",true},{"trigger","int",0}},
    definitions={
        D.fact("Done",""),
        D.command("Open","n:int",{
            a.set(board,"trigger",a.arg("n")),a.queue(a.actor(),"Work"),a.invoke("Vote.respond"),
        }),
        D.command("Change","",replace()),
        D.command("Refresh","",{a.invoke("Vote.refresh")}),
        D.procedure("Work","",{a.emit("Done")}),
        D.query("Top","","event",a.work_at(1)),
    },
    rules={D.rule("after","Substitution","Vote.PassRecorded",{
        a.when(a.eq(a.get(board,"trigger"),a.arg("count")),{
            a.set(board,"trigger",0),unpack(replace()),
        }),
    })},
},seats,cycle)
local base=require("lua.strata").open(arg[1],game)
local original,current={1,2,3},{1,3,4}
local function pass(s,work,actor,roster,count,nextSeat)
    local since=s:event()
    C.equal("entitled",s:query(actor,"Vote.canPass",{}),1)
    C.command(s,actor,"Vote.pass",{})
    local row=C.only(s,"Vote.PassRecorded",since)
    C.equal("passed work",row.top,work)
    C.equal("queue revision",row.revision,work)
    C.equal("fresh quorum",row.count,count)
    C.equal("voter",row.holder,actor)
    C.equal("successor",row.next,nextSeat)
    C.list("voting roster",s:items(row.roster),roster)
end

local function check(at,react)
    local s=base:fork()
    assert(s:submit(1,"Open",{react and at or 0}))
    local work=s:query(1,"Top",{})
    for i=1,at do
        pass(s,work,original[i%3+1],original,i,original[(i+1)%3+1])
    end
    if not react then assert(s:submit(1,"Change",{})) end
    s=C.recover(s)
    C.equal("reopened decision",#s:events("Done"),0)
    C.equal("still pending",s:work_state(work).status,"pending")
    C.equal("former voter",s:query(2,"Vote.canPass",{}),0)
    local start=({2,1,1})[at]
    if at==3 then
        -- The original successor has left. The rulebook explicitly reconciles the holder.
        C.equal("departed holder",s:query(1,"Vote.canPass",{}),0)
        assert(s:submit(1,"Refresh",{}))
    end
    for i=1,3 do
        local index=(start+i-2)%3+1
        pass(s,work,current[index],current,i,current[index%3+1])
        C.equal("resolved once",#s:events("Done"),i==3 and 1 or 0)
    end
    C.equal("work completed",C.recover(s):work_state(work).status,"resolved")
end

for i=1,2 do check(i,false) end
for i=1,3 do check(i,true) end
