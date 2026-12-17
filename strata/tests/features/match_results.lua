-- A three-team relay can end by score or elimination. Seat order is deliberately
-- different from entity identity, and cleanup changes the values used to decide.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local board=a.ref(2)
local clock=S.Time.clock{name="Route",subject=board,field="stage",initial="idle",stages={
    {name="idle"},{name="race",from={"idle"}},{name="done",from={"race"}},
}}
local objects=S.Definitions()
local team,teams=objects:participants("Team",{seats={4,1,3}})
local points=objects:field("points","int",0)
local out=S.Condition.define("Eliminated",{where=function(read) return a.lt(read(points),0) end})
local function cleanup()
    return {
        a.each(teams(),"team",{a.set(a.var("team"),points,0)}),
        a.queue(a.ref(1),"Notify"),
    }
end

local function game(result)
    local defs={
        D.procedure("Notify","",{}),
        D.command("Schedule","",{a.queue(a.actor(),"Notify")}),
        D.command("Score","first:int second:int third:int",{
            a.batch({a.set(a.ref(4),points,a.arg("first")),a.set(a.ref(1),points,a.arg("second")),
                a.set(a.ref(3),points,a.arg("third"))}),
        }),
        D.command("Finish","",{a.emit("LegEnded"),result.check(),result.check()}),
        D.query("Prediction","","int",result.preview()),
        D.query("Queued","","int",a.queued()),
        D.fact("LegEnded",""),
    }
    local book=S.compose({
        entities={{id=1},{id=2},{id=3},{id=4}},definitions=defs,
        rules={D.rule("after","Late","Result.decided",{a.queue(a.ref(1),"Notify")})},
    },clock,objects:library(),out)
    local spec=S.Match.install(book,"Relay",{scope=board,clock="Route",terminal="done",result=result,
        open={a.invoke("Route.enter.race")}})
    local s=engine.open(arg[1],spec)
    assert(s:submit(1,"Relay.start",{}) and s:submit(1,"Schedule",{}))
    return s
end

local function complete(s,values,expected,winner,group)
    assert(s:submit(1,"Score",values))
    local before=s:save()
    assert(s:query(1,"Prediction",{})==expected and s:save()==before)
    assert(s:submit(1,"Finish",{}))
    s=s:restore(s:save())
    local result=S.Match.inspectResult(s,"Relay")
    assert(result.status==(winner and "decided" or "adjudication") and result.winner==winner)
    assert(result.code==expected and table.concat(result.qualified,",")==group)
    assert(table.concat(result.players,",")=="4,1,3")
    assert(s:query(1,"Queued",{})==0 and s:get(4,"points")==0 and s:get(1,"points")==0)
    assert(S.Match.inspect(s,1,"Relay").state=="complete" and #s:events("Result.decided")==1)
    local final=s:save()
    assert(not s:submit(1,"Score",{0,0,0}) and s:save()==final and s:replay():save()==final)
end

local score=S.Prefabs.scoreVictory("Result",{
    players=teams,score=points,threshold=10,on="LegEnded",cleanup=cleanup(),
})
local relay=game(score)
assert(relay:submit(1,"Score",{4,9,3}) and relay:submit(1,"Finish",{}))
assert(S.Match.inspectResult(relay,"Relay").status=="ongoing" and relay:query(1,"Queued",{})==1)
complete(relay:fork(),{3,10,2},2,1,"1")
complete(relay:fork(),{10,12,2},4,nil,"4,1")

local survival=S.Prefabs.lastStanding("Result",{players=teams,eliminated=out,cleanup=cleanup()})
local race=game(survival)
assert(race:submit(1,"Score",{-1,1,2}) and race:submit(1,"Finish",{}))
assert(S.Match.inspectResult(race,"Relay").status=="ongoing")
complete(race:fork(),{1,-1,-1},1,4,"4")
complete(race:fork(),{-1,-1,-1},4,nil,"")

local exact=S.Match.result("Result",{players=teams,cleanup=cleanup(),checks={{
    name="Exact",qualifies=function(seat) return a.eq(a.get(seat,points),7) end,
    decide=function(group) return a.eq(a.count(group),1) end,
}}})
complete(game(exact),{10,11,7},3,3,"3")

local function rejectRoster(players,reason)
    local race=game(S.Prefabs.lastStanding("Result",{players=players,eliminated=out.test}))
    local before=race:save()
    local ok,why=race:submit(1,"Finish",{})
    assert(not ok and why:find(reason,1,true))
    assert(race:save()==before and S.Match.inspectResult(race,"Relay").status=="ongoing")
end
rejectRoster(a.empty(),"empty participant roster")
rejectRoster(a.list(a.ref(4),a.ref(4)),"duplicate participant")

-- A live adjustment can decide immediately. A silent group write leaves
-- the same decision to the rule that owns the complete group.
local earned=S.Quantity.define("Earned",{maximum=10})
local win=S.Prefabs.scoreVictory("Points",{players=teams,score=earned,threshold=3,on=earned})
local sprint=S.compose({
    entities={{id=1},{id=2},{id=3},{id=4}},
    definitions={
        D.command("Silent","",{earned.write(a.actor(),3)}),
        D.command("Award","",{a.discard(earned.change(a.actor(),3))}),
        D.command("Judge","",{win.check()}),
    },
},objects:library(),earned)
local start=engine.open(arg[1],S.Match.install(sprint,"Sprint",{
    clock=clock,terminal="done",open={clock.enter("race")},result=win,
}))
assert(start:submit(1,"Sprint.start",{}))
local silent=start:fork()
assert(silent:submit(4,"Silent",{}) and S.Match.inspectResult(silent,"Sprint").status=="ongoing")
assert(silent:submit(1,"Judge",{}) and S.Match.inspectResult(silent,"Sprint").winner==4)
assert(start:submit(3,"Award",{}) and S.Match.inspectResult(start,"Sprint").winner==3)
assert(start:save()==start:replay():save() and silent:save()==silent:replay():save())
local hidden=S.Resource.define("Silent",{publish=false})
assert(not pcall(S.Settlement.define,"Invalid",{scope=board,condition=out,on={hidden},
    treatments={{name="Treat",where=function() return true end,apply=function() return {} end}},
}))
