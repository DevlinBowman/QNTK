-- Release two independent holds in either order. Clearing the last hold
-- enables the clock, but only a declared command boundary may drive it.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local clock=S.Time.clock{name="Shift",subject=one,field="stage",initial="idle",stages={
    {name="idle"},{name="waiting",from={"idle"},automatic="Confirm"},{name="done",from={"waiting"}},
}}
local book={
    entities={{id=1},{id=2}},fields={{"locked","bool",true}},
    definitions={
        D.command("Clear","",{a.set(a.actor(),"locked",false)}),
        D.command("Continue","",{}),
        D.procedure("Confirm","",{
            a.let("answer",a.prompt("confirm",two,0,1)),
            a.emit("Confirmed",a.var("answer")),
            a.invoke("Shift.enter.done"),
        }),
        D.fact("Confirmed","answer:int"),
    },
}
local function install(change)
    local spec={clock=clock,scope=one,terminal="done",start="Begin",started="running",
        hold=a.get(one,"locked"),holds={second=a.get(two,"locked")},
        open={a.invoke("Shift.enter.waiting")},resume={"Continue"}}
    for key,value in pairs(change) do spec[key]=value end
    return S.Match.install(book,"Workday",spec)
end
local function invalid(change,reason)
    local ok,why=pcall(install,change)
    C.equal("invalid clock policy",ok,false)
    assert(why:find(reason,1,true),why)
end
invalid({holds={default=true}},"invalid match hold")
invalid({holds={[""]=true}},"invalid match hold")
invalid({automatic={{"waiting","Confirm"}}},"duplicate continuation")
invalid({pending={}},"expected a pending declaration")
invalid({clock={stages={}}},"expected a clock")
for _,limit in ipairs({65537,1.5,"1"}) do invalid({limit=limit},"invalid match step limit") end

local function status(s,state,first,second)
    local before=s:save()
    for actor=1,2 do
        local view=S.Match.inspect(s,actor,"Workday")
        C.equal("clock state",view.state,state)
        C.equal("first hold",view.holds.default,first)
        C.equal("second hold",view.holds.second,second)
    end
    C.unchanged("clock inspection",s,before)
end

local base=require("lua.strata").open(arg[1],install({}))
status(base,"setup")
C.command(base,1,"Continue",{},"not started")
C.command(base,1,"Begin",{})
status(base,"held",true,true)
for first=1,2 do
    local s=base:fork()
    C.command(s,first,"Clear",{})
    C.command(s,1,"Continue",{})
    status(s,"held",first==2 or nil,first==1 or nil)
    C.equal("no premature request",s:pending(2),nil)
    C.command(s,3-first,"Clear",{})
    s=C.recover(s)
    status(s,"automatic")
    C.equal("await boundary",s:pending(2),nil)
    assert(s:submit(1,"Continue",{}))
    s=C.recover(s)
    status(s,"input")
    C.equal("private confirmation",s:pending(1),nil)
    for answer=0,1 do
        local branch=s:fork()
        assert(branch:answer(2,branch:pending(2),answer))
        status(branch,"complete")
        C.equal("one confirmation",C.only(branch,"Confirmed").answer,answer)
        C.command(branch,1,"Continue",{},"match complete")
        C.recover(branch)
    end
end
