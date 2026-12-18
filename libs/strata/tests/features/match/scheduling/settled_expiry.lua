-- Exercise delayed cleanup across separate inputs. Eligibility is measured
-- against the opening occurrence, including after a save or a renewal.
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard.watch")
local S=require("lua.strata")
local x=a.ref(1)
local boundary=a.arg("boundary")
local book=D.compose({entities={{id=1}}},W.library(1),{
    definitions={
        D.fact("Window",""),D.fact("Closed","boundary:event"),
        D.command("Begin","",{a.emit("Window")}),
        D.command("Finish","boundary:event",{a.emit("Closed",boundary)}),
        D.command("Register","",{},"ref",a.invoke("Bind",1,x,x,0,1,0)),
        D.command("Withdraw","item:ref",{a.invoke("Revoke",a.arg("item"))}),
        D.query("Active","","list",W.match(1,x,"candidate")),
    },
    rules={W.expire_at("Clean","Window",1,nil,"Closed")},
})
local s=S.open(arg[1],book)
local old=assert(s:submit(1,"Register",{}))
local withdrawn=assert(s:submit(1,"Register",{}))
assert(s:submit(1,"Begin",{}))
local opened=s:events("Window")[1]
assert(s:submit(1,"Withdraw",{withdrawn}))
local fresh=assert(s:submit(1,"Register",{}))
assert(#s:query_items(1,"Active",{})==2 and #s:events("Binding.expired")==0)
local before=s:save()
local accepted,reason=s:submit(1,"Finish",{s:events("Register")[1]})
assert(not accepted and reason=="invalid expiration boundary" and s:save()==before)
s=s:restore(before)
assert(s:submit(1,"Finish",{opened}))
local receipt=s:entry(s:position(s:events("Binding.expired")[1]))
local retired=s:items(receipt.args[2])
assert(receipt.args[1]==opened and #retired==1 and retired[1]==old)
local active=s:query_items(1,"Active",{})
assert(#active==1 and active[1]==fresh)
assert(s:submit(1,"Begin",{}) and s:submit(1,"Finish",{s:events("Window")[2]}))
assert(#s:query_items(1,"Active",{})==0 and s:save()==s:replay():save())
