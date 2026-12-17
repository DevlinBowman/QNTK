-- External openings and split departures can overlap delayed cleanup.
-- A stale visit must neither release a second stay nor resurrect a temporary unit.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local unit,visit=a.arg("unit"),a.arg("visit")
local place=S.Presence.define("Port",{
    split=true,externalEntry=true,exportCurrent=true,key="vessel",
    current="Stay",spawn="Arrive",finish="Release",retiring="final departure",
    temporary=function(who) return a.get(who,"disposable") end,
    release=function(who,entry) return {a.emit("Released",a.id(who),entry)} end,
})
local book=S.compose({
    fields={{"disposable","bool",false}},entities={{id=1},{id=2},{id=3,disposable=true}},
    definitions={
        D.fact("Released","who:id visit:event"),D.fact("Ticket",""),
        D.command("Issue","",{},"event",a.publish("Ticket")),
        D.command("Enter","unit:ref visit:event",{place.spawn(unit,visit)}),
        D.command("Leave","unit:ref",{place.leave(unit)}),
        D.command("Close","unit:ref visit:event",{place.finish(unit,visit)}),
    },
},S.Creation.library(),place)
local base=require("lua.strata").open(arg[1],book)
local function issue(s) return assert(s:submit(1,"Issue",{})) end
for _,id in ipairs({2,3}) do
    local s=base:fork()
    C.command(s,1,"Enter",{id,0},"missing entry event")
    local first=issue(s)
    C.command(s,1,"Enter",{id,first})
    C.command(s,1,"Leave",{id})
    s=C.recover(s)
    local second=issue(s)
    C.command(s,1,"Close",{id,second})
    C.equal("unrelated cleanup",#s:events("Released"),0)
    if id==3 then
        C.command(s,1,"Enter",{id,second},"final departure")
        C.command(s,1,"Close",{id,first})
        C.equal("retired temporary",pcall(s.get,s,id,"disposable"),false)
    else
        C.command(s,1,"Enter",{id,second})
        C.equal("new opening",s:query(1,"Stay",{id}),second)
        C.command(s,1,"Leave",{id})
        C.command(s,1,"Close",{id,first})
        C.equal("stale cleanup",#s:events("Released"),1)
        C.command(s,1,"Close",{id,second})
        C.command(s,1,"Close",{id,second})
    end
    s=C.recover(s)
    local rows=s:events("Released")
    C.equal("one cleanup per stay",#rows,id==3 and 1 or 2)
    for i,event in ipairs(rows) do
        local row=s:inputsAt(event,"Released")
        C.equal("released opening",row.visit,i==1 and first or second)
        C.equal("released identity",row.who,id)
    end
end
