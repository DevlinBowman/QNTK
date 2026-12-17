-- A voted turn may grant a second turn. The same end gate resumes the
-- original destination after fresh consent, even if the scoring rule changes.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Engine=require("lua.strata")
local board=a.ref(3)
local function flag(key) return a.get(board,key) end
local function enter(stage) return a.invoke("Game.enter."..stage) end
local clock=S.Time.clock{
    name="Game",subject=board,field="stage",sequence=true,stages={
        {name="idle"},
        {scope="turn",stages={
            {name="play",from={"idle","end"},restart="turn",manual={to="end"}},
            {name="end",released={branches={
                {label="return",resume=true},
                {label="extra",when=flag("bonus"),to="play",defer={at="end",to="score"},
                    before={a.set(board,"bonus",false)}},
                {label="skip",when=flag("skip"),to="done"},
                {label="normal",to="score"},
            }}},
        }},
        {name="score",automatic={to="done"}},
        {name="done",from={"score","end"}},
    },
}
local seats=S.Participants.define("Seats",{seats={1,2}})
local priority=S.Priority.define("Vote",{
    scope=board,participants=a.invoke("Seats.eligible"),first=1,
    window=a.invoke("Game.is.end"),passBoundary=a.invoke(clock.scopes.turn.visit),
    advance={a.invoke("Round.release")},
})
local game=S.compose({
    entities={{id=1},{id=2},{id=3}},fields={{"bonus","bool",false},{"skip","bool",false}},
    definitions={
        D.command("Grant","",{a.set(board,"bonus",true)}),
        D.command("Skip","",{a.set(board,"skip",true)}),
        D.query("Playing","","bool",clock.at("play")),
        D.command("Finish","",{clock.advance("play")}),
        D.command("Cancel","",{a.invoke("Game.abandon")}),
    },
},clock,seats,priority)
game=S.Match.install(game,"Round",{scope=board,clock="Game",terminal="done",open={enter("play")}})
local s=Engine.open(arg[1],game)
local function status() return S.Match.inspect(s,1,"Round") end
local function vote(session)
    assert(session:submit(1,"Vote.pass",{}))
    assert(session:submit(2,"Vote.pass",{}))
end
assert(s:submit(1,"Round.start",{}))
assert(clock.contains("turn","play") and not clock.contains("turn","idle"))
assert(clock.stageName(clock.code("play"))=="play" and s:query(1,"Playing",{})==1)
local first=status().visits.turn
assert(s:submit(1,"Grant",{}) and s:submit(1,"Finish",{}))
local ending=status().boundary
local edge=S.Time.transition(s,"Game",ending)
assert(edge.from=="play" and edge.to=="end" and s:query(1,"Playing",{})==0)
vote(s)
local extra=S.Time.choice(s,1,"Game",ending)
assert(extra.label=="extra" and status().stage=="play" and status().visits.turn~=first)
assert(s:submit(1,"Skip",{}) and s:submit(1,"Finish",{}))
assert(S.Time.preview(s,1,"Game").label=="return")
local cancelled=s:fork()
assert(cancelled:submit(1,"Cancel",{}) and S.Time.preview(cancelled,1,"Game").label=="skip")
vote(cancelled)
assert(#cancelled:events("Game.score.beginning")==0 and cancelled:save()==cancelled:replay():save())
local second=status().boundary
assert(s:submit(1,"Vote.pass",{}) and status().state=="release")
s=s:restore(s:save())
assert(s:submit(2,"Vote.pass",{}) and status().state=="complete")
assert(S.Time.choice(s,1,"Game",second).resumed==extra.deferred.event)
assert(#s:events("Game.score.beginning")==1 and #s:events("Game.turn.exited")==2)
assert(s:save()==s:replay():save())
