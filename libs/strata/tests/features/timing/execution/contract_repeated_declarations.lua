-- A declaration can repeat inside one invocation. Both admission and
-- inspection must use the actual execution, even when a lookup is amended.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local T,Declaration=S.Timing,S.Declaration
local profile=T.define{activation=T.Requested,execution=T.Queued,interruption=T.Open,allowance={true}}

local function request()
    return Declaration.commit{profile=profile,source=a.actor(),
        work={proc="Deliver",controller=a.actor(),args={}}}
end

local function command(graph,typed)
    local steps,owner
    if typed then
        local Task=S.Action "Task" {}
        local Plan=S.Concept "Plan" {steps=S.Parameter.many(Task.check)}
        local schedule=Task:define "Schedule" {build=function() return request()[1] end}
        owner=Plan "Route" {steps={schedule{}}}
        steps=Task:compose(owner,"steps",{},graph:scope(owner))
    else
        steps=request()
    end
    local cmd=D.command("Run","n:int",{a.times(a.arg("n"),steps),a.emit("Outside")})
    cmd.declaration=owner
    return cmd
end

local function open(typed,policy)
    local graph=S.Symbols.catalog()
    local rules={}
    if policy then rules[1]=D.rule("before","Limit","Declaration.by.work",{policy}) end
    local spec=S.compose({entities={{id=1}},rules=rules,definitions={
        command(graph,typed),D.fact("Outside",""),D.fact("Effect",""),
        D.procedure("Deliver","",{a.emit("Effect")}),
        D.command("Next","work:event",{a.resolve_at(a.arg("work"))}),
    }},Declaration.library(),T.library({Later=profile}))
    return Session.open(arg[1],graph:compile(spec))
end

local function check(s,typed)
    local seen={}
    local pushes=s:events("Declaration.pushed")
    C.equal("pushes",#pushes,2)
    for i=2,1,-1 do
        local w=s:inputsAt(pushes[i],"Declaration.pushed").work
        local outcome=Declaration.outcome(s,1,w)
        local d=outcome.declaration
        assert(d.request~=0 and not seen[d.request])
        seen[d.request]=true
        C.equal("lookup by request",Declaration.inspect(s,1,"request",d.request).work,w)
        C.equal("request packet",d.packet,d.request)
        C.equal("work packet",outcome.packet,d.packet)
        for _,event in ipairs({d.commitment,d.push,d.finish,w}) do
            C.equal("evidence",s:packet_of(event),d.packet)
        end
        local app=s:occurrence(d.packet).application
        if typed then C.equal("site",app.site,"steps.1") else assert(not app) end
        C.command(s,1,"Next",{w})
        local ctx=s:context(s:latest("Effect").event)
        C.equal("resolution",ctx.packet,d.packet)
        C.equal("resolved item",ctx.work,w)
    end
    C.recover(s)
end

for _,typed in ipairs({true,false}) do
    local s=open(typed)
    C.command(s,1,"Run",{0})
    C.equal("skipped request",#s:events("Declaration.committed"),0)
    C.command(s,1,"Run",{2})
    for _,event in ipairs(s:events("Outside")) do C.equal("outside",s:packet_of(event),0) end
    for _,host in ipairs({s:fork(),C.recover(s),s:replay()}) do check(host,typed) end
end

local function amended(policy)
    local s=open(true,policy)
    C.command(s,1,"Run",{2})
    local pushes=s:events("Declaration.pushed")
    local first=s:inputsAt(pushes[1],"Declaration.pushed").work
    local second=s:inputsAt(pushes[2],"Declaration.pushed").work
    return s,first,second
end
local s,w=amended(a.amend("work",a.opening()))
assert(s:query(1,"Declaration.by.work",{w})==0 and not Declaration.inspect(s,1,"work",w))
local redirect,original,other=amended(a.amend("work",a.work_at(1)))
local d=Declaration.inspect(redirect,1,"work",original)
C.equal("redirected commitment",d.commitment,redirect:query(1,"Declaration.by.work",{original}))
C.equal("redirected work",d.work,other)
local denied,item=amended(a.deny("restricted lookup"))
C.rejects("restricted lookup",Declaration.inspect,denied,1,"work",item)
