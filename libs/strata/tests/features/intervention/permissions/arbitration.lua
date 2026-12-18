-- Follow an expired permission to its selected source and ensure independent replacements
-- share one priority order, even when the winning destination fails ordinary validation.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local passage=dofile("../../examples/strata/rulebook/passage.lua")
local function fixture(grounded)
    local game=dofile("../../examples/strata/rulebook/game.lua")
    game.entities[3].grounded=grounded
    game.entities[4].control=1
    game=passage(game)
    game=R.extend(game,"EnterSpot",{Glide={priority=5,where=true,suppress=a.get(a.arg("unit"),"grounded")}})
    return D.compose(game,{definitions={
        D.command("Grant","",{a.invoke("Crossing",a.ref(3))}),
        D.command("Travel","",{},"event",a.invoke("Move",a.ref(3),a.ref(6))),
    }})
end
local function check(grounded)
    local s=S.open(arg[1],fixture(grounded))
    assert(s:submit(1,"Grant",{}))
    local result=assert(s:submit(1,"Travel",{}))
    s=s:restore(s:save())
    local why=R.explain(s,result,"EnterSpot")
    assert(#why==1 and why[1].grant=="EnterSpot.grant."..(grounded and "Passage" or "Glide"))
    if grounded then
        assert(why[1].provider==1 and why[1].uses==1 and why[1].subject==3)
        assert(not pcall(s.get,s,why[1].binding,"uses"))
    else assert(not why[1].binding) end
    assert(s:save()==s:replay():save())
end
check(true)
check(false)
local normal=R.redirect(fixture(false),"Move","to",{Later={priority=2,where=true,value=a.ref(6)}})
local early={priority=1,where=true,value=a.ref(7)}
local altered=R.redirect(normal,"Move","to",{Earlier=early})
assert(not pcall(R.redirect,altered,"Move","to",{Tie=early}))
local s=S.open(arg[1],altered)
local saved=s:save()
local probes=s:probe(1,{{query="Move.allowed",args={3,6}},{command="Travel",args={}}})
assert(not probes[1].ok and probes[1].reason==probes[2].reason,"redirected projection disagrees with execution")
assert(probes[1].requested==6 and probes[1].effective==7 and probes[1].parameter=="to")
assert(s:query(1,"Move.allowed",{3,6})==0 and s:save()==saved)
local result,why,signal=s:submit(1,"Travel",{})
assert(not result and why=="Move.check.adjacent" and signal.requested==6 and signal.effective==7)
assert(saved==s:save() and S.open(arg[1],normal):submit(1,"Travel",{}))

-- A redirect can rescue the original proposal too. A losing branch must
-- never evaluate its value, even when the projection runs inside a query.
local valid=R.redirect(fixture(false),"Move","to",{
    Rescue={priority=1,where=a.eq(a.original("to"),a.ref(7)),value=a.ref(6)},
    Unused={priority=2,where=true,value=a.nth(a.empty(),1)},
})
local b=S.open(arg[1],valid)
local prior=b:save()
assert(b:query(1,"Move.allowed",{3,7})==1 and b:save()==prior)
assert(b:submit(1,"Step",{3,7}) and b:get(3,"location")==6 and b:save()==b:replay():save())

local function reject(phase,steps,detail)
    local book=fixture(false)
    table.insert(book.rules,D.rule(phase,"Unsafe","Move.allowed",steps))
    local ok,reason=pcall(S.open,arg[1],book)
    assert(not ok and reason:find(detail,1,true),tostring(reason))
end
reject("after",{},"queries cannot have after rules")
reject("before",{a.set(a.ref(3),"flight",true)},"before rules may only inspect or amend")
reject("before",{a.discard(a.prompt("wait",a.actor(),0,1))},"cannot suspend")
reject("before",{a.discard(a.create())},"read only program")
reject("before",{a.invoke("Relocate",a.ref(3),a.ref(6))},"read only program")
