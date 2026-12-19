-- A dispatcher chooses a response for another controller. Only the selected
-- program may run and its inputs remain bound across both suspensions.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local graph=S.Symbols.catalog()
local owner=S.Symbols.define("Action","Dispatch")
local scope=graph:scope(owner)
local function menu(id)
    return S.Selection.options("route",{
        {id="stop",effects={a.emit("Arrived",0)}},
        {id=id,effects={S.Selection.may("finish",{a.emit("Arrived",a.arg("parcel"))},a.ref(1))}},
    },a.ref(2))
end
local step=scope:lower(menu("deliver"),"route")
assert(not pcall(function() scope:lower(menu("return"),"collision") end))
assert(not pcall(menu,"stop"))
local game=graph:compile({entities={{id=1},{id=2}},definitions={
    D.fact("Arrived","parcel:int"),
    D.command(owner,"parcel:int",{step}),
    D.command("Manual","",{},"int",a.prompt("OptionsFor.route",a.ref(2),1,2)),
}})
local s=require("lua.strata").open(arg[1],game)

-- The prompt text and range alone cannot identify a menu invocation.
local manual=s:fork()
assert(manual:submit(1,"Manual",{}))
manual=C.recover(manual)
local plain=assert(manual:pending(2))
assert(plain.name=="OptionsFor.route" and plain.options==nil)
assert(manual:answer(2,plain,2)==2)
assert(s:submit(1,"Dispatch",{27}))
s=C.recover(s)
local request=assert(s:pending(2))
assert(not s:pending(1) and request.name=="route" and request.options[2]=="deliver")
local before=s:save()
assert(not s:answer(1,request,1) and not s:answer(2,request,3) and s:save()==before)
local stop=s:fork()
assert(stop:answer(2,stop:pending(2),1))
assert(C.only(stop,"Arrived").parcel==0)
assert(s:answer(2,request,2))
s=C.recover(s)
assert(s:pending(1).name=="finish" and not s:pending(2))
assert(s:answer(1,s:pending(1),1))
local record=s:record("Selection","OptionsFor.route")
local receipt,event=C.only(s,record.receipt)
assert(s:query(2,record.latest,{receipt.work})==event)
assert(receipt.offeredTo==2 and record.options[receipt.selected]=="deliver")
assert(C.only(s,"Arrived").parcel==27)
C.recover(s)
