-- Keep attribution after a sponsor retires. Only dependent grants should
-- expire when authority changes or an endpoint is released.
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard").Bindings
local S=require("lua.strata")
local sponsor,account=a.ref(2),a.ref(1)
local function issue(name,anchor,scope)
    return D.command(name,"",{},"ref",W.assign{
        kind=1,origin=a.id(sponsor),anchor=anchor,subject=account,scope=scope,
    })
end
local book=D.compose({entities={{id=1},{id=2},{id=3}},definitions={
    issue("Independent",account,0),issue("Sponsored",sponsor,1),issue("UntilDeparture",sponsor,0),
    D.command("Move","unit:ref",{a.emit("Changed",a.arg("unit"))}),
    D.command("Depart","",{W.release(sponsor),a.retire(sponsor)}),
    D.command("Close","",{W.release(account)}),
    D.fact("Changed","unit:ref"),
    D.query("Benefits","","list",W.match(1,account,"benefit")),
},rules={W.expire_source("EndSponsorship","Changed",a.arg("unit"),1)}},W.library(1))

local s=S.open(arg[1],book)
local detached=assert(s:submit(1,"Independent",{}))
local transfer=assert(s:submit(1,"Sponsored",{}))
local anchored=assert(s:submit(1,"UntilDeparture",{}))
assert(s:submit(1,"Move",{3}) and #s:query_items(1,"Benefits",{})==3)
assert(s:submit(1,"Move",{2}) and #s:query_items(1,"Benefits",{})==2)
local event=s:events("Binding.expired")[1]
assert(s:items(s:entry(s:position(event)).args[2])[1]==transfer)
assert(s:get(anchored,"source")==2)
assert(s:submit(1,"Depart",{}))
s=s:restore(s:save())
local left=s:query_items(1,"Benefits",{})
assert(#left==1 and left[1]==detached and s:get(detached,"bindingOrigin")==2)
assert(s:submit(1,"Close",{}) and #s:query_items(1,"Benefits",{})==0)
assert(s:save()==s:replay():save())
