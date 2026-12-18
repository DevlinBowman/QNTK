-- Compare batched decisions with actual submissions, including redirects, rejection after suspension and private information.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local bind=require("lua.viewer")

local function board()
    return dofile("../../examples/strata/rulebook/game.lua")
end
local function step(spot)
    return {command="Step",args={3,spot},data={spot=spot}}
end

local function movement()
    local s=S.open(arg[1],board())
    local before=s:save()
    local results=s:probe(1,{
        step(6),step(7),{query="Move.allowed",args={3,6}},step(4),step(77),
        {command="Move.allowed",args={3,6}},{query="Step",args={3,6}},
    })
    assert(#results==7 and results.revision==0)
    for _,i in ipairs({1,3}) do
        local v=results[i]
        assert(not v.ok and v.status=="blocked" and v.reason=="Move.check.occupancy")
        assert(v.parameter=="to" and v.requested==6 and v.effective==6)
    end
    assert(results[2].reason=="Move.check.adjacent" and results[4].reason=="Move.check.destination")
    for i=5,7 do assert(results[i].status=="invalid" and not results[i].reason) end
    local ok,why,bounce=s:submit(1,"Step",{3,6})
    assert(not ok and why==results[1].reason and bounce.operation=="Move" and bounce.effective==6)
    local _,_,invalid=s:submit(1,"Step",{3,77})
    assert(not invalid and s:save()==before)
    assert(not pcall(s.probe,s,1,{step(7)},1))
    assert(not pcall(s.probe,s,1,{{command="Step",query="Move.allowed",args={3,6}}}))
end

local function redirect()
    local book=board()
    book.entities[4].location=7
    book.rules={D.rule("before","Divert","Move",{a.amend("to",a.ref(7))})}
    local s=S.open(arg[1],book)
    local before=s:save()
    local v=s:probe(1,{{query="Move.allowed",args={3,6}},step(6)})
    assert(v[1].ok and v[1].status=="allowed" and not v[2].ok)
    assert(v[2].reason=="Move.check.adjacent" and v[2].effective==7 and v[2].requested==6)
    local _,_,bounce=s:submit(1,"Step",{3,6})
    assert(bounce.parameter=="to" and bounce.requested==6 and bounce.effective==7)
    assert(s:save()==before)
end

local function projection()
    local game=board()
    game.entities[3].flight=true
    local s=S.open(arg[1],game)
    local candidates={step(6),step(7),step(4),step(6)}
    local surface={disclosure="legal",fields={},candidates=function() return candidates end}
    local view={version=1,kind="view"}
    local private=bind(s,1,surface)(view)
    assert(not private.blocked and #private.routes==2)
    surface.feedback={Step={Move={["Move.check.adjacent"]="tooFar"}}}
    local endpoint=bind(s,1,surface)
    local before=s:save()
    local snapshot=endpoint(view)
    assert(#snapshot.routes==2 and #snapshot.blocked==1 and s:save()==before)
    local row=snapshot.blocked[1]
    assert(row.reason=="tooFar" and row.data.spot==7 and not row.args and not row.route and not row.effective)
    row.data.spot=5
    assert(endpoint(view).blocked[1].data.spot==7)
    assert(endpoint{version=1,kind="submit",revision=0,id="x",route=snapshot.routes[1].route})
    assert(#endpoint(view).routes==0 and #endpoint(view).blocked==0)
    assert(s:save()==s:replay():save())
end

local function transaction()
    local game={entities={{id=1}},fields={{"value","int",0}},definitions={
        D.command("Count","",{a.set(a.actor(),"value",a.sample(1,9))}),
        D.command("Undo","",{a.retract("Count",a.history("Count"))}),
        D.command("Wait","",{
            a.set(a.actor(),"value",99),
            a.guard(a.eq(a.prompt("number",a.actor(),0,1),1),"needOne"),
        }),
        D.command("Skip","",{a.deny("denied")}),
        D.query("Hidden","","bool",false),
        D.query("Crash","","bool",a.eq(a.div(1,0),0)),
        D.procedure("Fail","",{a.deny("inner")}),
        D.command("Recover","",{a.discard(a.attempt("Fail"))}),
    }}
    local s=S.open(arg[1],game)
    local before=s:save()
    local proposals={{command="Count"},{command="Wait"},{command="Skip"},{query="Hidden"},
        {query="Crash"},{command="Recover"}}
    local rows=s:probe(1,proposals)
    local mask=s:viability(1,proposals,0)
    assert(mask.revision==0 and #mask==#rows)
    for i,row in ipairs(rows) do
        assert(mask[i]==row.ok)
        assert((mask.waiting[i]==true)==(row.status=="waiting"))
        assert((mask.invalid[i]==true)==(row.status=="invalid"))
    end
    assert(rows[1].ok and rows[2].ok and rows[2].status=="waiting" and not s:pending(1))
    assert(rows[3].reason=="denied" and rows[4].status=="blocked" and not rows[4].reason)
    assert(rows[5].status=="invalid" and rows[6].ok and before==s:save())
    assert(s:submit(1,"Count",{}))
    local saved=s:save()
    assert(s:probe(1,{{command="Undo"}})[1].takeback and saved==s:save())
    assert(s:submit(1,"Wait",{}))
    local paused=s:save()
    local offer=s:pending(1)
    local ok,why,bounce=s:answer(1,offer,0)
    assert(not ok and why=="needOne" and bounce.operation=="Wait" and s:save()==paused)
    assert(s:answer(1,offer,1) and s:save()==s:replay():save())
end

movement()
redirect()
projection()
transaction()
