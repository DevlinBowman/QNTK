-- A pending choice, a decline and an interrupt compete for the same
-- exploration budget. Check reachability without publishing a speculative move.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local s=require("lua.strata").open(arg[1],{entities={{id=1},{id=2}},definitions={
    D.command("Start","n:id",{a.may("item",a.offer("pick",a.ref(2),a.entities()),{
        a.guard(a.eq(a.var("item"),a.arg("n")),"wrong item"),
    })}),
    D.interrupt("Intervene","",{a.guard(false,"no")}),
}})
local saved=s:save()
local function model(branch)
    local spec={complete=true,terminal=branch:revision()>1,actors={1,2},automatic=0,wakeups=0}
    if branch:revision()==0 then
        spec.commands={{actor=1,command="Start",args={2}},{actor=1,command="Start",args={1}}}
    else spec.commands={{actor=1,command="Intervene"}} end
    return spec
end
for _,limits in ipairs({{depth=-1},{states=0},{inputs=1.5},{depth=math.huge},{inputs="2"}}) do
    local ok,why=pcall(s.explore,s,model,limits)
    assert(not ok and why:find("invalid exploration limit",1,true),why)
end
local ok,why=pcall(s.explore,s,function() return {} end)
assert(not ok and why:find("declare whether this state is terminal",1,true),why)
for budget=1,11 do
    local result=s:explore(model,{inputs=budget})
    C.equal("spent inputs",result.attempts,math.min(10,budget))
    C.equal("partial coverage",result.incomplete,budget<10)
    C.equal("truncated search",result.truncated,budget<10)
    if budget>=10 then
        C.equal("two declines and two answers",result.states,7)
        C.equal("no dead ends",#result.findings,0)
    end
    C.unchanged("exploration isolation",s,saved)
end
-- The original diagnostic must survive exploration. An invalid command
-- cannot establish a dead end, even under an otherwise complete model.
local invalid=s:explore(function()
    return {actors={1},complete=true,terminal=false,commands={{actor=1,command="Unknown",args={}}},
        automatic=0,wakeups=0}
end)
C.equal("no dead end proof",invalid.findings[2].report.code,"progress.suspected")
C.equal("invalid command",invalid.findings[1].report.code,"input.unknown")
C.equal("incomplete on invalid input",invalid.incomplete,true)
C.unchanged("failed exploration",s,saved)
for _,missing in ipairs({"actors","automatic","wakeups"}) do
    local result=s:explore(function()
        local state={complete=true,terminal=false,actors={1},automatic=0,wakeups=0}
        state[missing]=nil
        if missing=="actors" then state.actors={} end
        return state
    end)
    C.equal("unknown exits",result.incomplete,true)
    C.equal("no false proof",result.findings[1].report.code,"progress.suspected")
end
