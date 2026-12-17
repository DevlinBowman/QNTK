-- A copy with no inherited fields still has provenance. Queued
-- retirement must cite the retirement job and retain the original basis.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local bare=S.Creation.define("Bare",{
    copy=a.arg("source"),params="source:ref",controller=two,origin=a.id(one),
    accepts=function(source) return {{"allowed",a.eq(source,two),reason="wrong basis"}} end,
})
local item=a.arg("item")
local book=S.compose({
    entities={{id=1},{id=2,n=9}},fields={{"n","int",0}},
    definitions={
        D.command("Make","source:ref",{},"ref",a.invoke("Bare",a.arg("source"))),
        D.command("Later","item:ref",{},"event",a.enqueue(one,"Dispose",item)),
        D.procedure("Dispose","item:ref",{a.invoke("Creation.retire",item)}),
        D.command("Finish","",{a.resolve()}),
    },
},S.Creation.library(),bare)
local s=require("lua.strata").open(arg[1],book)
C.equal("initial roster",S.Creation.inspect(s,1,2),nil)
local before=s:save()
local ok,why=s:submit(1,"Make",{1})
assert(not ok and why:find("wrong basis",1,true))
C.unchanged("no allocation",s,before)
local id,created=s:submit(1,"Make",{2})
assert(id,created)
C.equal("default value",s:get(id,"n"),0)
local work,queued=s:submit(1,"Later",{id})
assert(work,queued)
C.command(s,1,"Finish",{})
local result=S.Creation.inspect(s,1,id)
C.equal("retired by work",result.retirementWork,work)
C.equal("basis",result.basis,2)
C.equal("controller",result.controller,2)
C.equal("origin",result.origin,1)
C.recover(s)
