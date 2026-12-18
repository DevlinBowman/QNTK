-- A delivery route can restart a leg or exit two nested scopes together.
-- The dispatcher can pause on the exit without hiding the next visit.
local S=require("lua.standard")
local engine=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local board=a.ref(1)
local function layout()
    return {name="Route",subject=board,field="stage",sequence=true,stages={
        {name="idle"},
        {scope="route",stages={
            {scope="leg",stages={
                {name="depart",from={"idle","inspect","depart"},restart="leg",enter={
                    a.when(a.get(board,"wait"),{a.discard(a.prompt("ready",board,0,1))}),
                }},
                {name="inspect"},
            }},
            {name="home"},
        }},
        {name="done",from={"route"}},
    }}
end

local function command(name,stage)
    return D.command(name,"",{a.invoke("Route.enter."..stage)})
end
local function make()
    local clock=S.Time.clock(layout())
    local game=S.compose({entities={{id=1},{id=2}},fields={{"wait","bool",false}},
        definitions={
            command("Start","depart"),command("Inspect","inspect"),command("Restart","depart"),
            command("Return","home"),command("Finish","done"),
            D.interrupt("Skip","",{a.invoke("Route.enter.done")}),
            D.command("Wait","",{a.set(board,"wait",true)}),
            D.command("Abort","",{a.invoke("Route.enter.home"),a.guard(false,"abort")}),
        },
    },clock)
    local loan=S.Time.duration("Loan",{clock=clock,scope="leg",edge="exited"})
    local out=S.compose(game,loan,{
        definitions={D.command("Borrow","",{a.invoke("Loan.start",board,1)})},
        rules={D.rule("after","ConfirmReturn",clock.scopes.leg.exited,{
            a.when(a.get(board,"wait"),{a.discard(a.prompt("receipt",a.ref(2),0,1))}),
        })},
    })
    return out,clock
end
local game,clock=make()
local s=engine.open(arg[1],game)
assert(s:submit(1,"Start",{}))
assert(#s:events("Route.leg.entered")==1,"no leg opening")

local function visit(session,key) return session:query(1,clock.scopes[key].visit,{}) end
local leg,route=visit(s,"leg"),visit(s,"route")
local function crossing(session,events)
    local group=session:context(events[1]).publication
    assert(group~=0)
    for i,id in ipairs(events) do assert(session:group_member(group,i)==id) end
end
crossing(s,{route,leg,s:events("Route.depart.beginning")[1]})
assert(s:submit(1,"Borrow",{}) and s:submit(1,"Inspect",{}))
assert(visit(s,"leg")==leg and visit(s,"route")==route)
assert(#s:events("Route.leg.exited")==0 and s:query(1,"Loan.remaining",{1})==1)
local before=s:save()
assert(not s:submit(1,"Abort",{}) and s:save()==before)
local terminal=s:fork()
assert(terminal:submit(1,"Finish",{}))
crossing(terminal,{terminal:events("Route.leg.exited")[1],terminal:events("Route.route.exited")[1],
    terminal:events("Route.done.beginning")[1]})
assert(visit(terminal,"route")==0 and visit(terminal,"leg")==0)
assert(terminal:save()==terminal:replay():save())
assert(s:submit(1,"Wait",{}))
for i=1,2 do
    local prior=visit(s,"leg")
    assert(s:submit(1,"Restart",{}))
    assert(s:pending(1).name=="ready" and s:query(1,"Route.boundary",{})==0)
    local pending=s:save()
    local ok,reason=s:submit(1,"Skip",{})
    assert(not ok and reason=="clock transition in progress" and pending==s:save())
    assert(visit(s,"leg")==0 and #s:events("Route.leg.exited")==i-1)
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),1))
    assert(s:pending(2).name=="receipt" and not s:pending(1))
    local closing=s:events("Route.leg.exited")[i]
    assert(s:entry(s:position(closing)).args[4]==prior)
    assert(visit(s,"leg")~=prior and visit(s,"route")==route)
    crossing(s,{closing,visit(s,"leg"),s:events("Route.depart.beginning")[i+1]})
    s=s:restore(s:save())
    assert(s:answer(2,s:pending(2),1))
    assert(s:save()==s:replay():save())
end
assert(#s:events("Loan.expired")==1)
local expiry=s:entry(s:position(s:events("Loan.expired")[1]))
assert(expiry.args[2]==s:events("Route.leg.exited")[1])
local bad=layout()
bad.stages[2].stages[2].restart="leg"
assert(not pcall(S.Time.clock,bad))
