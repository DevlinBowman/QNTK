-- A single signal reaches two named subscriptions. The first treatment
-- claims each matching subject, and observers see all group edits together.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local function due(x) return a.get(x,"due") end
local function clear(x) return a.set(x,"due",false) end
local group={
    name="Group",where=function() return true end,
    group=function(pool) return {a.each(pool,"unit",{clear(a.var("unit"))})} end,
    publish=function(subject) return {a.emit("Treated",subject)} end,
}
local function bad(name)
    return S.Consequence{when=due,treatments={{name=name,where=due,apply=clear}}}
end
for _,v in ipairs({false,""}) do C.rejects("missing or duplicate treatment",bad,v) end
local spec={scope=one,active=a.get(one,"enabled"),watch={"due","due"},
    consequence={when=due,treatments={group}},on={
        {name="First",event="Tick",subject=one},{name="Second",event="Tick",subject=two},
    },affected=function() return a.list(two) end,
}
local run=S.Settlement.define("Treat",spec)
local s=require("lua.strata").open(arg[1],S.compose({
    entities={{id=1},{id=2}},fields={{"enabled","bool",false},{"due","bool",true}},
    definitions={
        D.fact("Tick",""),D.fact("Treated","who:ref"),
        D.command("TickNow","",{a.emit("Tick")}),
        D.command("All","",{
            a.set(one,"enabled",true),run.settle(a.list(two,one,two)),
        }),
    },rules={D.rule("after","Stable","Treated",{
        a.guard(a.negate(a.either(due(one),due(two))),"partially treated"),
    })},
},run))
local record=s:record("Settlement","Treat")
C.equal("first subscription",record.triggers.Tick,"First")
C.list("unique watch",record.watch,{"due"})
C.command(s,1,"TickNow",{})
C.equal("disabled",#s:events("Treated"),0)
C.command(s,1,"All",{})
s=C.recover(s)
local facts=s:events("Treated")
C.equal("unique treatment",#facts,2)
for i,event in ipairs(facts) do
    C.equal("frozen order",s:inputsAt(event,"Treated").who,3-i)
    C.equal("published together",s:context(event).count,2)
end
