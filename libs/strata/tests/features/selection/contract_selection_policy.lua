-- Caller context and explicit source must coexist. A custom candidate
-- policy owns the pool while the default controller owns the answer.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local Q=S.Selection
local a=require("lua.author")
local C=require("tests.contracts.check")
local graph=S.Symbols.catalog()
local define=S.Symbols.define
local owner=define("Action","Run")
local one,two=a.ref(1),a.ref(2)
local scope=graph:scope(owner,{origin=one,source=one})
local function options(extra)
    local items={{id="keep",effects={a.emit("Stayed")}},{id="send",effects={a.emit("Sent")}}}
    if extra then items[3]={id="stop",effects={}} end
    return Q.options("route",items)
end
local menu=scope:lower(options(false),"menu")
local ok,why=pcall(scope.lower,scope,options(true),"alias")
assert(not ok and why:find("conflicting option ids",1,true),why)
local confirm=scope:lower(Q.pick("recipient",a.list(one,two)),"recipient")
local node=define("Concept","Node")
local jobs=define("Selector","Tasks",{work=true})
local pending=scope:lower(Q.candidates(jobs),"pending")
local selector=define("Selector","Other",{contextual=true,pattern=true,result=node})
local selected=scope:lower(Q.from(selector,"other",{source=two}),"other")
local reused=graph:scope(define("Action","Reuse")):lower(selected,"reused")
local policy={public=true,items=function(_,origin,source) return a.list(source,origin) end,
    matches=function() return true end}
local delegated=scope:lower(Q.pick("recipient",a.list(one,two),two),"delegated")
local book=graph:compile({entities={{id=1},{id=2}},definitions={
    D.fact("Sent",""),D.fact("Stayed",""),
    D.command(owner,"",{menu},"ref",confirm),
    D.query("Jobs","","event_list",pending),
    D.command("Reuse","",{},"ref",reused),
    D.command("Delegate","",{},"ref",delegated),
    D.command("Select","",{},"ref",selected),
}},policy)
local s=require("lua.strata").open(arg[1],book)
C.list("no tasks",s:query_items(1,"Jobs",{}),{})
local delegatedSession=s:fork()
assert(delegatedSession:submit(1,"Delegate",{}))
delegatedSession=C.recover(delegatedSession)
C.equal("private list",delegatedSession:pending(1),nil)
local private=assert(delegatedSession:pending(2))
C.list("delegated pool",private.choices,{1,2})
assert(not delegatedSession:answer(1,private,1))
C.equal("delegated pick",delegatedSession:answer(2,private,2),2)
C.recover(delegatedSession)
local repeatCall=s:fork()
assert(repeatCall:submit(1,"Reuse",{}))
C.list("reused operation",repeatCall:pending(1).choices,{2,1})
C.equal("independent controller",repeatCall:answer(1,repeatCall:pending(1),2),2)
C.recover(repeatCall)
assert(s:submit(2,"Select",{}))
C.list("explicit source",s:pending(2).choices,{2,1})
C.equal("policy pool",s:answer(2,s:pending(2),1),1)
assert(s:submit(2,"Run",{}))
s=C.recover(s)
C.equal("private menu",s:pending(1),nil)
local offer=s:pending(2)
C.list("menu names",offer.options,{"keep","send"})
assert(s:answer(2,offer,2))
s=C.recover(s)
C.equal("selected branch",#s:events("Sent"),1)
C.equal("other branch",#s:events("Stayed"),0)
C.equal("implicit chooser",C.only(s,"Options.route.selected").offeredTo,2)
C.equal("recipient",s:answer(2,s:pending(2),1),1)
C.recover(s)
