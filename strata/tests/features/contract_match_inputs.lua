-- Validate match wiring before game admission. A rule-specific second
-- elimination criterion must not leak into the next checkpoint.
local a=require("lua.author")
local S=require("lua.standard")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one=a.ref(1)
local pool=a.list(one,a.ref(2))
local reject=C.rejects
reject("missing match clock",S.Match.install,{},"Match",{clock="Turn"})
reject("expected a clock",S.Match.install,{},"Match",{clock={}})
reject("missing result policy",S.Match.result,"End",{checks={{name="Missing"}}})
reject("expected a clock beat",S.Priority.define,"Window",{scope=one,participants=pool,beat={}})
reject("distribution requires",S.Distribution.define,"Share",{recipients=pool})
reject("missing requirement name",R.action,"Do",{requires={{1,true}},apply={}})
reject("missing redirect condition",R.redirect,{},"Choose","item",{Change={value=one,priority=1}})
reject("expected integer priority",R.redirect,{},"Choose","item",{Change={value=one,where=true}})
reject("closed projection",R.redirect,{rules={{name="Choose.redirect.item.preview"}}},"Choose","item",{})
local redirect=R.redirect({definitions={D.command("Choose","item:ref",{},"ref",a.arg("item"))}},
    "Choose","item",{Change={value=one,where=true,priority=1}})
C.equal("one rule",#redirect.rules,1)
local game=D.compose({entities={{id=1},{id=2}}},redirect)
local s=require("lua.strata").open(arg[1],game)
C.equal("redirected",s:submit(1,"Choose",{2}),1)
C.recover(s)
local clock=S.Time.clock{name="Turn",field="stage",subject=one,initial="First",sequence=true,
    stages={{name="First"},{name="Over"}}}
local function install(changes)
    local spec={clock=clock,terminal="Over",scope=one}
    for k,v in pairs(changes) do spec[k]=v end
    return S.Match.install({},"Round",spec)
end
reject("missing pending work view",install,{pending="Missing"})
reject("duplicate continuation",install,{automatic={{"First","Start"}},released={{"First","Other"}}})
reject("invalid match hold",install,{holds={[1]=true}})
local manual=S.Time.clock{name="Manual",field="step",subject=one,sequence=true,
    stages={{name="First",manual={to="Over"}},{name="Over"}}}
reject("duplicate continuation",install,{clock=manual,automatic={{"First","Next"}}})
-- A bare pending declaration leaves the default hold to the match.
local view=S.Pending.define("Inbox")
local bare={entities={{id=1}},definitions={
    D.command("Queue","",{a.queue(one,"Job")}),D.procedure("Job","",{}),
}}
local bind=require("lua.standard.match.bind")
local bound=bind(bare,{pending=view})
C.equal("bare binding",bound.records.Pending.Inbox,view.records.Pending.Inbox)
C.equal("original fragment",bare.records,nil)
local assembled=S.Match.install(bound,"Round",{clock=clock,pending=view,scope=one,terminal="Over"})
C.equal("default hold",assembled.records.Match.Round.pending.hold,"pending")
local session=require("lua.strata").open(arg[1],assembled)
C.command(session,1,"Round.start",{})
C.command(session,1,"Queue",{})
C.equal("busy",session:query(1,"Inbox.busy",{}),1)
C.recover(session)
local function victory(options)
    options.players=pool
    options.eliminated=function() return false end
    return S.Prefabs.lastStanding("Result",options)
end
reject("choose named checks",victory,{checks={},on="Done"})
local result=victory{checks={{name="Reduced",also=function(player) return a.eq(player,one) end},
    {name="All"}}}
local policy=result.build(one,"Turn","Over",clock.stages.Over.signal)
local session=require("lua.strata").open(arg[1],S.compose({entities={{id=1},{id=2}}},clock,policy))
local first=session:query(1,"Reduced.preview",{})
local nextCheck=session:query(1,"All.preview",{})
C.equal("single survivor",first,2)
C.equal("both remain",nextCheck,0)
C.recover(session)
