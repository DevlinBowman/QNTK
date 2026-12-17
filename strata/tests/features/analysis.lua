-- Verify authoring warnings independently of admission. Exercise indirect paths, conditional
-- recursion, contradictory subjects, and queued work introduced through a dispatch family.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local a=require("lua.author")
local lib=arg[1]
local function report(book)
    local called={}
    local valid,errors,findings=S.check(lib,book,nil,function(w) called[#called+1]=w end)
    assert(valid and #errors==0 and #called==#findings)
    for i,w in ipairs(findings) do assert(w==called[i] and w.severity=="warning") end
    return findings
end

local function extend(name,parent)
    return R.concept(name,{extends=parent,where=function() return true end})
end
local queries={entities={{id=1}},definitions={
    extend("Unit","Permanent"),extend("Permanent","Unit"),
    {kind="query",name="Guarded",result="bool",params="stop:bool",body={
        a.when(a.negate(a.arg("stop")),{a.discard(a.invoke("Guarded",true))}),a.finish(true),
    }},
}}
local cycles=report(queries)
assert(#cycles==1 and cycles[1].code=="logic.query_cycle")
assert(table.concat(cycles[1].path,"/")=="Unit/Permanent/Unit")
assert(S.open(lib,queries):query(1,"Guarded",{0})==1)

local function ready(name) return a.get(a.arg(name),"ready") end
local first=ready("unit")
local base={fields={{"ready","bool",false}},entities={{id=1}},definitions={
    R.concept("Permanent",{where=function() return false end}),
    R.concept("Ready",{where=function(subject) return a.get(subject,"ready") end}),
}}
local function action(second)
    return R.action("Use",{params="unit:ref other:ref",requires={
        {"enabled",first},{"disabled",a.negate(ready(second))},
        {"qualifies",concept="Ready",parameter="unit"},
    },apply={}})
end
assert(#report(D.compose(base,action("other")))==0)
local impossible=report(D.compose(base,action("unit"),R.action("Exhaust",{
    params="target:ref",requires={{"type",concept="Permanent",parameter="target"}},apply={},
})))
assert(#impossible==2 and impossible[1].conflict=="enabled" and impossible[1].requirement=="disabled")
assert(impossible[2].action=="Exhaust" and impossible[2].code=="logic.impossible_requirement")

local function routed(include,key)
    local tier={"Common"}
    if include then tier[2]="Rare" end
    return D.compose({entities={{id=1}},definitions={
        D.command("Play","key:int",{a.emit("Signal",a.arg("key"))}),D.fact("Signal","key:int"),
        D.ability("Rare","",{}),D.ability("Common","",{}),
        D.command("Next","",{a.invoke("Settle")}),
    },rules={D.rule("after","Grant","Signal",{
        a.discard(a.enqueue_by("Rewards",key or a.arg("key"),a.actor())),
    })},routes={D.route("Rewards",1,"Common"),D.route("Rewards",2,"Rare")}},
        R.resolution("Settle",{tiers={tier},tie="newest"}))
end
assert(#report(routed(true))==0)
local findings=report(routed(false))
assert(#findings==1 and findings[1].code=="logic.unranked")
assert(findings[1].constraint=="Rare" and findings[1].via=="Grant")
local fixed=report(routed(false,1))
assert(#fixed==1 and fixed[1].code=="logic.unreachable_ability" and fixed[1].operation=="Rare")
local absent=report(routed(true,3))
assert(absent[1].code=="logic.missing_route_key" and absent[1].key==3)
local unused=D.ability("Unused","",{a.guard(a.invoke("Permanent",a.controller()),"type")})
local ok,errors,warnings=C.check(lib,base,unused)
assert(ok and #errors==0 and #warnings==2)
assert(warnings[1].code=="logic.impossible_requirement" and warnings[1].operation=="Unused")
assert(warnings[2].code=="logic.unreachable_ability" and warnings[2].operation=="Unused")
local broken,failures,skipped=C.check(lib,base,D.ability("Bad","",{a.invoke("Unknown")}))
assert(not broken and #failures==1 and #skipped==0)

-- Conditional recursion stops at zero. Only eager prefixes imply an inevitable call cycle.
local n=a.arg("n")
local countdown={entities={{id=1}},definitions={
    D.query("Countdown","n:int","bool",a.and_then(a.lt(0,n),a.invoke("Countdown",a.sub(n,1)))),
}}
assert(#report(countdown)==0 and S.open(lib,countdown):query(1,"Countdown",{4})==0)

local fallthrough={entities={{id=1}},definitions={
    {kind="query",name="Again",params="flag:bool",result="bool",body={
        a.when(a.arg("flag"),{a.discard(1)}),a.finish(a.invoke("Again",false)),
    }},
}}
local unconditional=report(fallthrough)
assert(#unconditional==1 and unconditional[1].code=="logic.query_cycle")
