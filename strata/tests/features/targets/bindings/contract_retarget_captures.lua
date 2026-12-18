-- A retained target must still belong to its captured visit. Replacement
-- renews that evidence only on the edited occurrence, even across a copy.
local S=require("lua.standard")
local Q,T=S.Selection,S.Targets
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local unit=S.Symbols.define("Concept","Unit")
local allowed=S.Symbols.define("Query","ReadyUnit")
local roster=S.Symbols.define("Query","Roster",{result=unit,contains=allowed})
local pool=Q.filter("Ready",roster)
local first=T.bind("first",pool)
local stamp=a.get(a.ref(1),"turn")
local capture={name="stamp",type="int",value=stamp,
    onRetarget=function(item,last) return a.negate(a.lt(last,a.get(item,"joined"))) end}
local plan=T.define{targets={first,T.bind("second",pool,{exclude=first})},captures={capture}}
local swap=Q.Retarget.define("Swap",{
    key=function() return 1 end,distinct=true,receipt="Swapped",targeting="Includes",
    authorized=function(_,item) return a.eq(a.owner_at(item),a.actor()) end,
    requires={{"open",a.get(a.ref(1),"open"),reason="window closed"}},
    entries={{key=1,proc="Job",plan=plan}},
})
local work=a.arg("work")
local game=S.compose({entities={{id=1},{id=2},{id=3},{id=4}},fields={
    {"turn","int",1},{"joined","int",1},{"open","bool",true},
},definitions={
    D.query(allowed,"item:ref","bool",a.negate(a.eq(a.arg("item"),a.ref(1)))),
    D.query(roster,"","list",a.list(a.ref(2),a.ref(3),a.ref(4))),
    D.procedure("Job","targets:list stamp:int",{}),
    D.command("Start","",{},"event",a.enqueue(a.actor(),"Job",a.list(a.ref(2),a.ref(3)),stamp)),
    D.command("Copy","work:event",{},"event",a.copy_at(work)),
    D.command("Close","",{a.set(a.ref(1),"open",false)}),
    D.command("Return","item:ref",{a.set(a.ref(1),"turn",a.add(stamp,1)),a.set(a.arg("item"),"joined",stamp)}),
    D.command("Change","work:event from:ref to:ref",{a.invoke("Swap",work,a.arg("from"),a.arg("to"))}),
}},pool:build(true),swap)
local s=require("lua.strata").open(arg[1],game)
local original=assert(s:submit(1,"Start",{}))
local copy=assert(s:submit(1,"Copy",{original}))
local function check(id,expected,n)
    C.list("retarget slots",s:query_items(1,"Swap.current",{id}),expected)
    C.equal("capture renewal",s:work(id).args[2],n)
end
C.command(s,1,"Return",{2})
C.command(s,1,"Change",{copy,3,4},"illegal replacement target")
C.command(s,1,"Change",{copy,2,1},"illegal replacement target")
check(copy,{2,3},1)
C.command(s,1,"Change",{copy,2,4})
s=C.recover(s)
check(original,{2,3},1)
check(copy,{4,3},2)
C.list("retarget search",s:query_items(1,"Includes",{2}),{original})
C.list("common target",s:query_items(1,"Includes",{3}),{copy,original})
C.equal("receipt owner",C.only(s,"Swapped").work,copy)
C.command(s,1,"Close",{})
C.command(s,1,"Change",{copy,3,2},"window closed")
C.recover(s)
