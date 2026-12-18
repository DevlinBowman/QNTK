-- Verify a delayed cost and a choice after control loss or retirement without rolling back
-- unrelated accepted inputs. Run the new Ability through the published rulebook only.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local O=require("lua.standard.obligation.commitment")
local C=require("lua.standard.content")
local S=require("lua.strata")
local player,target=a.ref(1),a.ref(2)
local receipt=a.arg("receipt")
local function add(id,n) return a.set(id,"energy",a.add(a.get(id,"energy"),n)) end
local function eligible(id) return a.invoke("Friendly",player,id) end
local book=D.compose({
    entities={{id=1,energy=9},{id=2,energy=5,present=true},{id=3}},
    fields={{"energy","int",0},{"present","bool",false},{"controller","ref",1},{"score","int",0}},
    definitions={
        R.concept("Player",{where=function(id) return a.eq(id,player) end}),
        R.concept("Permanent",{where=function(id) return a.get(id,"present") end}),
        R.relation("Friendly",{from="Player",to="Permanent",where=function(p,t)
            return a.eq(a.get(t,"controller"),p)
        end}),
        R.selector("Allies",{items=a.lookup("present",true),concept="Permanent",relation="Friendly",origin=player}),
    },
},O.declare("Debt",{default=1,accept=eligible,
    debit=function(who,n) return {a.guard(a.negate(a.lt(a.get(who,"energy"),n)),"short"),add(who,a.sub(0,n))} end,
    compensate=function(id,n) return {a.when(a.exists(id),{add(a.recover(id),n)})} end,
}))
local charge=a.var("charge")
local request=R.choose("ally",{chooser=player,items=a.invoke("Allies"),
    apply=function(who) return {
        a.invoke("Debt.transfer",charge,who),
        a.discard(a.invoke("Debt.settle",charge)),
        a.set(player,"score",1),
    } end,
    unavailable={a.discard(a.invoke("Debt.settle",charge))},
})
local steps={a.let("charge",a.invoke("Debt.open",player,4,1))}
for _,step in ipairs(request) do steps[#steps+1]=step end
book=D.compose(book,R.action("Support",{requires={},apply=steps,result="event",value=charge}))
local api=C.interface(book)
book=C.install(book,{D.ability("Sponsor","",{},"event",api.Support{})})
book=D.compose(book,{definitions={
    D.command("Play","",{},"event",a.invoke("Sponsor")),
    D.interrupt("Steal","",{a.set(target,"controller",a.ref(3)),add(player,2)}),
    D.interrupt("Leave","",{a.retire(target),add(player,2)}),
    D.command("Settle","receipt:event",{},"bool",a.invoke("Debt.settle",receipt)),
    D.command("Shift","",{
        a.let("charge",a.invoke("Debt.open",player,4,1)),a.invoke("Debt.transfer",charge,target),
    },"event",charge),
    D.command("Remove","",{a.retire(target)}),
}})
local base=S.open(arg[1],book)
local function run(interrupt)
    local s=base:fork()
    local before=s:save()
    assert(s:probe(1,{{command="Play"}})[1].status=="waiting" and before==s:save())
    assert(s:submit(1,"Play",{}) and s:get(1,"energy")==8)
    local open=s:events("Debt.opened")[1]
    local chain=s:context(open).chain
    assert(chain~=0 and s:context(open).chain_finish==0)
    if interrupt then assert(s:submit(3,interrupt,{})) end
    s=s:restore(s:save())
    local choice=s:pending(1)
    local id=assert(s:answer(1,choice,2))
    if interrupt then
        local d=s:diagnostic()
        assert(d.policy=="fallback" and d.outcome=="committed" and d.chooser==1)
    end
    assert(not s:pending(1) and s:query(1,"Debt.active",{id})==0)
    local outcome=s:events(interrupt and "Debt.released" or "Debt.settled")[1]
    assert(s:context(outcome).chain==chain and s:context(open).chain_finish~=0)
    assert(s:get(1,"energy")==(interrupt and 11 or 8))
    assert(s:get(1,"score")==(interrupt and 0 or 1))
    if not interrupt then assert(s:get(2,"energy")==2) end
    local settled=s:save()
    assert(not s:submit(1,"Settle",{id}) and s:save()==settled and settled==s:replay():save())
end
run()
run("Steal")
run("Leave")
local debt=assert(base:submit(1,"Shift",{}))
assert(base:submit(1,"Remove",{}))
assert(base:submit(1,"Settle",{debt})==0 and base:get(1,"energy")==9)
assert(base:submit(1,"Play",{}) and not base:pending(1) and base:get(1,"energy")==9)
assert(base:save()==base:replay():save())
