-- A supplier can change visits after consent. Only periods for available
-- methods bind the answer, including when availability is a literal.
local C=require("tests.contracts.check")
local a=require("lua.author")
local D=require("lua.standard.definition")
local periods=require("lua.standard.payment.consent.periods")
local one=a.ref(1)
local function action(name,available,missing)
    local steps,commit={},{}
    local plan={}
    if not missing then
        plan.periods={{available=available,supplier=one,boundary=function(subject)
            return a.get(subject,"opening")
        end}}
    end
    periods.bind(plan,steps,commit)
    steps[#steps+1]=a.set(one,"opening",a.publish("Renew"))
    for _,step in ipairs(commit) do steps[#steps+1]=step end
    return D.command(name,"",steps)
end
local s=require("lua.strata").open(arg[1],{
    entities={{id=1}},fields={{"opening","event",0}},
    definitions={D.fact("Renew",""),action("Missing",nil,true),action("Free",false),
        action("Bound",true),action("Implicit"),action("Dynamic",a.eq(1,2))},
})
for _,name in ipairs({"Missing","Dynamic","Free"}) do
    C.command(s,1,name,{})
end
for _,name in ipairs({"Bound","Implicit"}) do
    C.command(s,1,name,{},"allowance expired")
end
C.equal("successful renewals",#s:events("Renew"),3)
C.recover(s)
