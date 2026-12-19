-- A replacement can be the only reader of a fact. Retain that evidence before
-- the queue changes, even when a host saves before choosing the replacement.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local lib=assert(arg[1])

local function book(mode,addressed)
    local change=addressed and a.rewrite_at(a.arg("work"),"First","Second") or a.rewrite("First","Second")
    return {entities={{id=1}},fields={{"total","int",0}},history={mode=mode},definitions={
        D.fact("Paid",""),D.fact("Ignored",""),
        D.procedure("First","",{}),
        D.procedure("Second","",{a.set(a.ref(1),"total",a.event_count("Paid"))}),
        D.command("Start","",{a.emit("Paid"),a.emit("Ignored")},"event",a.enqueue(a.actor(),"First")),
        D.command("Change","work:event",{change}),
        D.command("Finish","",{a.resolve()}),
    }}
end

local function verify(mode,addressed)
    local spec=book(mode,addressed)
    local s=S.open(lib,spec)
    local work=assert(s:submit(1,"Start",{}))
    local before=s:restore(s:save())
    assert(s:submit(1,"Change",{work}))
    local after=s:restore(s:save())
    assert(before:submit(1,"Change",{work}))
    for _,branch in ipairs({s,before,after}) do
        assert(branch:submit(1,"Finish",{}))
        assert(branch:get(1,"total")==1,mode.." lost the replacement's evidence")
        local plan=branch:retention()
        assert(plan.Second.reachable and not plan.Paid.transient)
        assert(plan.Ignored.transient==(mode~="inspection"))
        assert(#branch:events("Paid")==1)
        if mode~="gameplay" then assert(branch:replay():save()==branch:save()) end
    end
end

for _,addressed in ipairs({false,true}) do
    for _,mode in ipairs({"inspection","replay","gameplay"}) do verify(mode,addressed) end
end

-- A restricted match and a whole-book diagnostic deliberately use different roots.
local restricted=book("replay",true)
restricted.history.roots={"Start","Finish"}
local plan=S.open(lib,restricted):retention()
assert(not plan.Second.reachable and plan.Paid.transient)
local ranked=D.compose(restricted,{definitions={D.command("Next","",{a.invoke("Settle")})}},
    R.resolution("Settle",{tiers={{"First"}},tie="newest"}))
local ok,errors,warnings=S.check(lib,ranked)
assert(ok and #errors==0 and #warnings==1)
local issue=warnings[1]
assert(issue.code=="logic.unranked" and issue.operation=="Settle")
assert(issue.via=="Change" and issue.constraint=="Second")
