-- Verify capture independently of any game. A deferred proposal remembers its
-- original inputs and cannot spend another use by committing the same receipt.
local engine=require("lua.strata")
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local one,two=a.ref(1),a.ref(2)
local proposal=S.WatchSnapshot("Offers",{
    kind=11,subject=one,other=two,params="minimum:int",
    where=function(binding) return a.negate(a.lt(a.get(binding,"strength"),a.arg("minimum"))) end,
})
local snapshot=a.arg("snapshot")
local accept=a.invoke("Offers.commit",snapshot)
local book=S.compose({
    entities={{id=1},{id=2}},definitions={
        D.command("Offer","holder:ref uses:int value:int",{},"ref",
            a.invoke("Bind",11,one,a.arg("holder"),a.arg("uses"),0,a.arg("value"))),
        D.command("Prepare","minimum:int",{},"event",a.invoke("Offers.capture",a.arg("minimum"))),
        D.command("Accept","snapshot:event",{accept}),
        D.command("Abort","snapshot:event",{accept,a.guard(false,"late failure")}),
        D.query("Original","snapshot:event","int",a.at(snapshot,a.id(a.nth(proposal.items(snapshot),1)),"strength")),
    },
},S.Bindings.library(1),proposal)

local s=engine.open(arg[1],book)
local first=assert(s:submit(1,"Offer",{2,1,7}))
local second=assert(s:submit(1,"Offer",{1,2,6}))
assert(s:submit(1,"Offer",{1,1,2}))
local before=s:save()
local result=s:query_items(1,"Offers.matches",{5})
assert(#result==2 and result[1]==first and result[2]==second and s:save()==before)
local snapshot=assert(s:submit(1,"Prepare",{5}))
local later=assert(s:submit(1,"Offer",{2,1,10}))
before=s:save()
assert(not s:submit(1,"Abort",{snapshot}) and s:save()==before)
assert(s:submit(1,"Accept",{snapshot}))
assert(s:get(second,"uses")==1 and s:get(later,"uses")==1)
assert(s:query(1,"Original",{snapshot})==7)
before=s:save()
assert(not s:submit(1,"Accept",{snapshot}) and s:save()==before)
assert(s:replay():save()==before)
