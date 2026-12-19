-- A single bound controls construction and execution. Each use returns
-- its own amended value to its parent and retains its application identity.
local S=require("lua.standard")
local Session=require("lua.strata")
local a=S.Author
local target=a.ref(2)
local function battle(limit,capacity)
    local Damage=S.Action "Damage" {amount=S.Parameter.integer(0,limit)}
    local damage=Damage:operation(function(input)
        return {apply={a.set(target,"health",a.sub(a.get(target,"health"),input.amount))},
            result="int",value=input.amount}
    end)
    local Attack=S.Concept "Attack" {hits=S.Parameter.many(Damage.check)}
    local strike=Attack "Strike" {hits={Damage{amount=2},Damage{amount=5}}}
    local game=S.Catalog()
    local function report(hits)
        return {a.set(target,"first",hits[1]),a.set(target,"total",a.add(hits[1],hits[2]))}
    end
    local function bad() error("invalid assembly") end
    assert(not pcall(damage.command,damage,game,"Attack",strike,"hits",bad))
    assert(not game:used(Damage.symbol))
    local attack=damage:command(game,"Attack",strike,"hits",report)
    local rules={}
    if capacity then
        rules[1]=S.EventRule("before","Shield",Damage.symbol,{
            a.amend("amount",a.max(0,a.sub(a.arg("amount"),capacity))),
        })
    end
    local book=S.Compose({
        entities={{id=1},{id=2}},fields={{"health","int",10},{"total","int",0},{"first","int",0}},
        definitions={attack,S.Command("Direct","amount:int",{a.discard(damage.invoke(a.arg("amount")))})},
        rules=rules,
    },damage)
    assert(not pcall(Damage,{amount=limit+1}))
    local s=Session.open(arg[1],game:compile(book))
    assert(not s:fork():submit(1,"Direct",{limit+1}))
    assert(s:fork():submit(1,"Direct",{limit}))
    return s,Damage.symbol,strike
end

local function verify(session,damage,strike,capacity)
    local ids=session:events(damage)
    assert(#ids==2)
    local total=0
    for i,requested in ipairs({2,5}) do
        local trace=S.Symbols.explain(session,ids[i])
        local app=trace.operation.application
        assert(app.owner==strike.id and app.site=="hits."..i and app.definition==damage.id)
        local applied=math.max(0,requested-capacity)
        assert(trace.operation.inputs.amount==requested and trace.completion.inputs.amount==applied)
        if capacity>0 then
            local change=trace.amendments[1]
            assert(change.before==requested and change.after==applied)
        else assert(#trace.amendments==0) end
        total=total+applied
    end
    assert(session:get(2,"first")==math.max(0,2-capacity))
    assert(session:get(2,"health")==10-total and session:get(2,"total")==total)
end
for _,capacity in ipairs({false,2,8}) do
    local s,damage,strike=battle(capacity and 5 or 9,capacity)
    assert(s:submit(1,"Attack",{}))
    for _,view in ipairs({s,s:restore(s:save()),s:replay()}) do
        verify(view,damage,strike,capacity or 0)
    end
end
assert(not package.loaded.qntk)
