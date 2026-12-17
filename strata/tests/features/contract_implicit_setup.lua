-- Combine an unqualified clock, a supplied presence field and a
-- parameterless distribution. A copied field is visible to the next step.
local S=require("lua.standard")
local C=require("tests.contracts.check")
local D=require("lua.standard.definition")
local a=require("lua.author")
local one,two,three=a.ref(1),a.ref(2),a.ref(3)
local collections=require("lua.standard.collections")
local clock=require("lua.standard.clock").compile{
    name="Loop",subject=one,field="stage",initial="Idle",
    stages={{name="Idle",from={"Go"}},{name="Go",from={"Idle"}}},
}
C.equal("no prefix",clock.stages.Go.signal,"Go.beginning")
local visit=S.Presence.define("Visit",{present="live"})
local deal=S.Distribution.define("Grant",{
    items=a.list(two,three),recipients=a.list(one,two),
    apply=function(owner,item) return {a.set(item,"owner",owner)} end,
})
local game=S.compose({
    entities={{id=1,n=5},{id=2},{id=3}},fields={{"n","int",0},{"live","bool",false},{"owner","ref",1}},
    definitions={
        D.command("Run","",{
            visit.spawn(two),collections.copy(one,two,{"n"}),deal.distribute(),
        }),
    },
},clock,visit,deal,require("lua.standard.selection.filter").library())
local s=require("lua.strata").open(arg[1],game)
assert(s:submit(1,"Run",{}))
C.equal("existing presence field",s:get(2,"live"),1)
C.equal("copied value",s:get(2,"n"),5)
C.equal("first recipient",s:get(2,"owner"),1)
C.equal("second recipient",s:get(3,"owner"),2)
C.equal("one receipt",#s:events(deal.completed),1)
C.recover(s)
