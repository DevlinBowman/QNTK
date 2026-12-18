-- Check reachable dead ends and partial evidence without moving the tested match or publishing test inputs.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local s=S.open(arg[1],{entities={{id=1},{id=2}},definitions={
    D.command("Ask","",{
        a.let("n",a.prompt("amount",a.ref(2),1,2)),a.guard(a.lt(2,a.var("n")),"no answer"),
    }),
    D.command("Fault","",{a.discard(a.div(1,0))}),
    D.command("Done","",{}),
}})
local saved=s:save()
local function model(branch)
    local spec={actors={1,2},complete=true,terminal=false,automatic=0,wakeups=0}
    if branch:revision()==0 then
        spec.commands={{command="Done",actor=1},{command="Ask",actor=1}}
    else spec.terminal=not branch:pending(2) end
    return spec
end
local found
local result=s:explore(model,{onFinding=function(item) found=item end})
assert(result.states==3 and result.attempts==4 and not result.truncated and not result.incomplete)
assert(#result.findings==1 and result.findings[1]==found and #found.path==1)
assert(found.path[1].command=="Ask" and found.report.code=="progress.continuation_stalled")
assert(found.report.chooser==2 and found.report.cause.code=="rule.refused")
for _,limits in ipairs({{depth=0},{states=1},{inputs=3}}) do
    local short=s:explore(model,limits)
    assert(short.truncated)
    for _,item in ipairs(short.findings) do assert(item.report.code=="progress.suspected") end
end
local spec={actors={1,2},terminal=false,complete=true,wakeups=0,automatic=0}
local function current() return spec end
assert(s:explore(current).findings[1].report.code=="progress.session_stalled")
spec.complete=false
assert(s:explore(current).findings[1].report.code=="progress.suspected")
spec.wakeups=1
assert(#s:explore(current).findings==0)
spec.commands={{command="Fault",actor=1}}
local failure=s:explore(current)
assert(failure.incomplete and failure.findings[1].report.category=="fault")
assert(not pcall(s.explore,s,function(branch) branch:submit(1,"Done",{}) end))
assert(s:save()==saved and not s:diagnostic())
