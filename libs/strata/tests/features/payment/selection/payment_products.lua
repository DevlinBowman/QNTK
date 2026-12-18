-- A workshop accepts a part or waives the fee. Evidence must distinguish
-- absence from every real subject, including a player eligible to supply itself.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local Session=require("lua.strata")
local P,T=S.Payment,S.Targets
local action=S.Symbols.define("Action","Repair")
local bench=S.Symbols.define("Concept","Bench")
local benches=S.Symbols.define("Selector","Benches",{result=bench,query=S.Symbols.define("Query","Benches")})

local function workshop(pair)
    local graph=S.Symbols.catalog()
    local part=P.Selection{
        operation="ReturnPart",bind="part",subject=a.actor(),
        candidates=a.lookup("spare",true),amount=a.get(a.actor(),"fee"),
    }
    local terms={part}
    if pair then
        terms[2]=P.Selection{operation="ReturnPart",bind="extra",subject=a.actor(),candidates=a.lookup("spare",true)}
    end
    local destination=T.bind("destination",benches)
    local repair=T.command(graph,action,{
        payment=P.All{payer=a.actor(),source=a.actor(),terms=terms,
            authority={{"operator",a.eq(a.actor(),a.ref(1)),parameter="part",reason="not an operator"}}},
        targets={destination},queued=true,
        apply={
            a.set(destination,"fixed",true),
            a.when(part.present,{a.set(destination,"used",part.value)}),
        },
    })
    return S.compose({
        entities={{id=1,spare=true},{id=2,spare=true},{id=3},{id=4}},
        fields={{"spare","bool",false},{"fee","int",1},{"fixed","bool",false},{"used","ref",4}},
        records=graph:records(),
        definitions={
            D.query("Benches","","list",a.list(a.ref(3),a.ref(4))),
            D.procedure("ReturnPart","by:ref item:ref",{a.set(a.arg("item"),"spare",false)}),
            D.command("Waive","",{a.set(a.actor(),"fee",0)}),
            D.command("Finish","work:event",{a.resolve_at(a.arg("work"))}),
        },
    },repair,P.library({"ReturnPart"}),S.Declaration.library())
end

local function open() return Session.open(arg[1],workshop()) end
local function exercise(waived,paid)
    local s=open()
    if waived then assert(s:submit(1,"Waive",{})) end
    local record=s:record("Targets",action.id)
    local before=s:save()
    if waived then
        assert(not T.check(s,1,record,{},{part=1}).ok)
        assert(not T.submit(s,1,record,{},{part=2}))
    else
        assert(not T.check(s,1,record,{},{}).ok)
        assert(not T.submit(s,1,record,{},{part=3}))
    end
    assert(not T.submit(s,1,record,{},{part=0}) and before==s:save())
    local proposal={part=paid}
    assert(T.check(s,1,record,{},proposal).ok and s:save()==before)
    assert(T.submit(s,1,record,{},proposal))
    local prompt=assert(s:pending(1))
    assert(prompt.name=="destination" and not s:pending(2))
    local work=prompt.work
    local commitment=S.Declaration.inspect(s,1,"work",work)
    local receipt=P.inspect(s,1,commitment.payment)
    assert(commitment.status=="targeting" and #receipt.lines==(waived and 0 or 1))
    if paid then assert(receipt.lines[1].subject==paid) end
    local restored=open():restore(s:save())
    assert(not restored:answer(2,prompt,3) and restored:answer(1,prompt,3))
    assert(restored:submit(1,"Finish",{work}))
    assert(restored:get(3,"fixed")==1 and restored:get(3,"used")==(paid or 4))
    local products=P.products(restored,work,record)
    assert(products.part.present==not waived and products.part.subject==paid)
    assert(restored:save()==restored:replay():save())
end

-- Reporting an authority failure on "part" must never suppress the check
-- or expose candidates. Player two has a valid part but cannot repair.
local function permission()
    local s=open()
    local record=s:record("Targets",action.id)
    local before=s:save()
    local proposal={part=2}
    local result=T.check(s,2,record,{},proposal)
    assert(not result.ok and result.parameter=="part" and result.reason=="not an operator")
    local _,choices=T.choices(s,2,record,{},{})
    assert(#choices==0 and not T.submit(s,2,record,{},proposal))
    proposal.destination=3
    assert(not T.submit(s,2,record,{},proposal) and s:save()==before)
end

local function pair()
    local s=Session.open(arg[1],workshop(true))
    local record=s:record("Targets",action.id)
    local before=s:save()
    local name,items=T.choices(s,1,record,{},{part=1})
    assert(name=="extra" and #items==1 and items[1]==2 and before==s:save())
    assert(not T.submit(s,1,record,{},{part=1,extra=1}))
    assert(T.submit(s,1,record,{},{part=1,extra=2}))
    local prompt=s:pending(1)
    local results=P.products(s,prompt.work,record)
    assert(results.part.subject==1 and results.extra.subject==2)
end

permission()
pair()
exercise(true)
exercise(false,1)
exercise(false,2)

require("tests.support.cost_command")(arg[1])
