-- Fixed command arguments precede both explicit and deferred targeting.
-- Preserve the forwarded amount without smuggling it into the intent list.
local S=require("lua.standard")
local C=require("tests.contracts.check")
local a=require("lua.author")
local T=S.Targets
local unit=S.Symbols.define("Concept","Unit")
local choice=S.Symbols.define("Selector","Member",{result=unit})
local one,two=a.ref(1),a.ref(2)
local plan=T.define{targets={T.bind("who",choice)},items=function() return a.list(two) end}
local record={custom="keep"}
local game={entities={{id=1},{id=2}},fields={{"amount","int",0},{"chosen","list",0}},definitions={}}
local installed=plan:install{
    params="n:int",forward="amount:int",values={a.arg("n")},context={origin=one,controller=one},
    route="Send",record=record,definitions=game.definitions,
    commit=function(slots,intent)
        C.equal("selector slot",slots[1].name,"who")
        return {a.set(one,"amount",a.arg("amount")),a.set(one,"chosen",intent)}
    end,
}
C.equal("same descriptor",installed,record)
C.equal("preserved field",record.custom,"keep")
C.equal("deferred enabled",record.direct,true)
local s=require("lua.strata").open(arg[1],game)
C.list("explicit candidates",s:query_items(1,record.inputs[1].query,{7}),{2})
local before=s:save()
assert(not s:submit(1,"Send.play",{7,1}))
C.unchanged("invalid member",s,before)
assert(s:submit(1,"Send.play",{7,2}))
C.equal("full amount",s:get(1,"amount"),7)
C.list("explicit intent",s:items(s:get(1,"chosen")),{2})
assert(s:submit(1,"Send.declare.play",{9}))
C.equal("deferred amount",s:get(1,"amount"),9)
C.list("deferred intent",s:items(s:get(1,"chosen")),{})
C.recover(s)
