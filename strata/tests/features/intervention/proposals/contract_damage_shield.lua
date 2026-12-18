-- A game authors Attack and Damage once. Installing an independent Shield
-- rule changes the applied amount while preserving the original request.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local Session=require("lua.strata")
local amount=S.Parameter.integer(0,9)
local target=a.ref(2)
local Damage=S.Action "Damage" {
    amount=amount,
    build=function(use,_,get) return a.invoke(use.definition,get("amount")) end,
}
local input=S.Parameter.inputs {amount=amount}
local n=input.byName.amount
local damage=R.action(Damage.symbol,{
    params=input.params,requires=input.requires,
    apply={a.set(target,"health",a.sub(a.get(target,"health"),n))},
})
local Attack=S.Concept "Attack" {hits=S.Parameter.many(Damage.check)}
local strike=Attack "Strike" {hits={Damage {amount=5}}}
local function shield(capacity)
    return D.rule("before","Shield",Damage.symbol,{
        a.amend("amount",a.max(0,a.sub(n,capacity))),
    })
end

local function battle(capacity)
    local graph=S.Symbols.catalog()
    local hits=Damage:compose(strike,"hits",nil,graph:scope(strike))
    local command=D.command("Attack","",hits)
    command.declaration=strike
    local book=S.compose({
        entities={{id=1},{id=2}},fields={{"health","int",10}},
        definitions={command},rules=capacity and {shield(capacity)} or {},
    },damage)
    return Session.open(arg[1],graph:compile(book))
end

local function verify(session,prevented)
    local event=session:latest(Damage.symbol)
    local trace=S.Symbols.explain(session,event.event)
    local app=trace.operation.application
    assert(app.owner==strike.id and app.site=="hits.1" and app.definition==Damage.symbol.id)
    assert(trace.operation.inputs.amount==5 and trace.completion.inputs.amount==5-prevented)
    assert(session:get(2,"health")==5+prevented)
    if prevented>0 then
        local change=trace.amendments[1]
        assert(change.before-change.after==prevented)
    else
        assert(#trace.amendments==0)
    end
end
for _,capacity in ipairs({false,2,8}) do
    local s=battle(capacity)
    assert(s:submit(1,"Attack",{}))
    local prevented=math.min(capacity or 0,5)
    verify(s,prevented)
    verify(s:restore(s:save()),prevented)
    verify(s:replay(),prevented)
end
assert(not package.loaded.qntk)
