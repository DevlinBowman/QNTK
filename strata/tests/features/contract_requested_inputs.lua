-- A parameterless request with a named target plan receives an empty
-- context. It must retain a work identity and refuse event-only evidence.
local S=require("lua.standard")
local T=S.Timing
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local profile=T.define{activation=T.Requested,execution=T.Queued,interruption=T.Open,allowance={true}}
local profiles={Inspect=profile}
local plan=S.Targets.define{targets={}}
local _,_,params=plan:resolution()
local work={controller=a.actor(),proc="Inspect",plan=plan}
local request=T.request("Ask",profiles,"Inspect",work)
C.rejects("activation requires fresh event work",T.admit,profile,{
    controller=a.actor(),proc="Inspect",activation=a.opening(),
})
local book=S.compose({entities={{id=1}},definitions={
    request,D.procedure("Inspect",params,{a.emit("Checked",a.count(a.arg("targets")))}),
    D.fact("Checked","size:int"),D.command("Resolve","",{a.resolve()}),
}},T.library(profiles))
local s=require("lua.strata").open(arg[1],book)
C.command(s,1,"Ask",{})
C.equal("not immediate",#s:events("Checked"),0)
s=C.recover(s)
C.command(s,1,"Resolve",{})
C.equal("empty named context",C.only(s,"Checked").size,0)
C.recover(s)
