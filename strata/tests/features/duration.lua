-- Independently tick two clocks with overlapping names and verify deadlines across reactions, probes and replay.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local L=require("lua.standard")
local function schedule(name)
    return L.Time.clock{name=name,subject=a.ref(1),field=name..".cursor",initial="tick",stages={
        {name="tick",code=1,from={"tick"}},
    }}
end
local turn,round=schedule("Turn"),schedule("Round")
local ttl=L.Time.duration("Loan",{clock=turn,stage="tick",export={remaining=true}})
assert(not pcall(L.Time.duration,"Broken",{clock=turn,stage="wrong"}))
local subject=a.arg("subject")
local function game(rules)
    return L.compose({entities={{id=1},{id=2},{id=3}},rules=rules,definitions={
        D.command("Advance","",{a.invoke("Turn.enter.tick")}),
        D.command("Other","",{a.invoke("Round.enter.tick")}),
        D.command("Start","subject:ref ticks:int",{ttl.start(subject,a.arg("ticks"))}),
        D.command("Cancel","subject:ref",{ttl.cancel(subject)}),
        D.command("Retire","subject:ref",{a.retire(subject)}),
        D.query("Boundary","","event",a.last(ttl.expired,"boundary")),
    }},turn,round,ttl)
end
local function remaining(s,id) return s:query(1,"Loan.remaining",{id}) end
local s=S.open(arg[1],game())
assert(s:record("Duration","Loan").signal=="Turn.tick.beginning")
assert(not s:submit(1,"Start",{2,0}) and not s:submit(1,"Cancel",{2}))
assert(s:submit(1,"Start",{2,2}) and s:submit(1,"Start",{3,1}))
assert(s:submit(1,"Other",{}) and remaining(s,2)==2)
assert(s:submit(1,"Cancel",{3}) and s:submit(1,"Advance",{}))
assert(remaining(s,2)==1 and #s:events("Loan.expired")==0)
assert(not s:submit(1,"Start",{2,2147483647}))
local before=s:save()
assert(s:probe(1,{{command="Advance"}})[1].ok and s:save()==before)
s=s:restore(before)
assert(s:submit(1,"Advance",{}) and remaining(s,2)==0)
assert(s:query(1,"Boundary",{})==s:events("Turn.tick.beginning")[2])
assert(s:submit(1,"Start",{3,1}) and s:submit(1,"Retire",{3}) and s:submit(1,"Advance",{}))
assert(#s:events("Loan.expired")==1 and s:replay():save()==s:save())

local react=D.rule("after","Renew","Loan.expired",{
    a.when(a.eq(subject,a.ref(2)),{
        ttl.start(subject,3),a.invoke("Loan.cancel",a.ref(3)),
    }),
})
s=S.open(arg[1],game({react}))
assert(s:submit(1,"Start",{3,1}) and s:submit(1,"Start",{2,1}))
assert(s:submit(1,"Advance",{}) and #s:events("Loan.expired")==1)
assert(remaining(s,2)==3 and remaining(s,3)==0)
local block=D.rule("after","Refuse","Loan.expired",{a.guard(false,"stop")})
s=S.open(arg[1],game({block}))
assert(s:submit(1,"Start",{2,1}))
before=s:save()
assert(not s:submit(1,"Advance",{}) and before==s:save() and remaining(s,2)==1)

-- A nested boundary can occur before the outer boundary's expiry listener gets its turn.
local nested=D.rule("after","TickAgain","Turn.tick.beginning",{
    a.when(a.eq(a.event_count("Turn.tick.beginning"),1),{a.invoke("Turn.enter.tick")}),
})
s=S.open(arg[1],game({nested}))
assert(s:submit(1,"Start",{2,1}) and s:submit(1,"Advance",{}))
assert(#s:events("Turn.tick.beginning")==2 and #s:events("Loan.expired")==1)
assert(s:query(1,"Boundary",{})==s:events("Turn.tick.beginning")[1])
