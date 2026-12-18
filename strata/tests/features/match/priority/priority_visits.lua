-- Bind agreement to a chosen visit. A pass may span stages in one visit,
-- but a restart must invalidate even the final pass before it advances work.
local S=require("lua.standard")
local engine=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local board=a.ref(3)
local function enter(stage) return a.invoke("Trip.enter."..stage) end
local clock=S.Time.clock{
    name="Trip",subject=board,field="stage",sequence=true,
    stages={
        {name="idle"},
        {scope="leg",stages={
            {name="start",from={"idle","leg"},restart="leg"},
            {name="finish"},
        }},
    },
}
local seats=S.Participants.define("Crew",{seats={1,2}})
local function open(boundary)
    local cycle=S.Priority.define("Vote",{
        scope=board,participants=a.invoke("Crew.eligible"),first=1,
        window=true,passBoundary=a.invoke(boundary),
        advance={a.emit("Agreed")},
    })
    local game=S.compose({
        fields={{"restart","bool",false}},entities={{id=1},{id=2},{id=3}},
        definitions={
            D.command("Start","",{enter("start")}),
            D.command("Finish","",{enter("finish")}),
            D.command("RestartOnVote","",{a.set(board,"restart",true)}),
            D.fact("Agreed",""),
        },
        rules={D.rule("after","Restart","Vote.PassRecorded",{
            a.when(a.both(a.get(board,"restart"),a.eq(a.arg("count"),2)),{
                a.set(board,"restart",false),enter("start"),
            }),
        })},
    },clock,seats,cycle)
    local s=engine.open(arg[1],game)
    assert(s:query(1,"Vote.canPass",{})==0 and not s:submit(1,"Vote.pass",{}),"unopened vote")
    assert(s:submit(1,"Start",{}))
    assert(s:submit(1,"Vote.pass",{}))
    return s
end

local leg=clock.scopes.leg.visit
local s=open(leg)
local continued=s:fork()
assert(continued:submit(2,"Finish",{}))
assert(continued:submit(2,"Vote.pass",{}) and #continued:events("Agreed")==1)
assert(s:submit(2,"Start",{}))
s=s:restore(s:save())
assert(s:submit(2,"Vote.pass",{}) and #s:events("Agreed")==0,"new visit inherited a pass")
assert(s:submit(1,"Vote.pass",{}) and #s:events("Agreed")==1)
assert(s:save()==s:replay():save())

local stage=open("Trip.boundary")
assert(stage:submit(2,"Finish",{}))
assert(stage:submit(2,"Vote.pass",{}) and #stage:events("Agreed")==0,"new stage inherited a pass")
assert(stage:submit(1,"Vote.pass",{}) and #stage:events("Agreed")==1)

local interrupted=open(leg)
assert(interrupted:submit(2,"RestartOnVote",{}))
assert(interrupted:submit(2,"Vote.pass",{}) and #interrupted:events("Agreed")==0,"final pass escaped its visit")
assert(interrupted:submit(1,"Vote.pass",{}))
assert(interrupted:submit(2,"Vote.pass",{}) and #interrupted:events("Agreed")==1)
assert(interrupted:save()==interrupted:replay():save())
