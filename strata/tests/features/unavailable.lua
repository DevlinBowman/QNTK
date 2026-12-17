-- Distinguish an unavailable effect from a refused command. Exercise rollback,
-- fork isolation, resumed settlement and the native checkpoint sizing contract.
local ffi=require("ffi")
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local x=a.ref(1)
local check=D.export(D.procedure("Check","value:int",{
    a.require_available(a.lt(0,a.arg("value")),"expected positive","value"),
}))
local game={entities={{id=1}},fields={{"score","int",0}},definitions={
    check,
    D.command("Direct","",{a.set(x,"score",4),a.invoke("Check",0)}),
    D.command("Declare","",{a.queue(x,"Effect",0)}),
    D.command("Resolve","",{a.resolve(),a.set(x,"score",9)}),
    D.command("Edit","",{a.retarget("Effect","n",1),a.guard(false,"refuse")}),
    D.ability("Effect","n:int",{a.invoke("Check",a.arg("n"))}),
    D.command("Ask","",{a.invoke("Deferred"),a.set(x,"score",3)}),
    D.ability("Deferred","",{a.invoke("AskValue")}),
    D.export(D.procedure("AskValue","",{
        a.invoke("Check",a.prompt("number",x,0,1)),
    })),
    D.query("Depth","","int",a.queued()),
}}
local s=S.open(arg[1],game)
local ok,why,signal=s:submit(1,"Direct",{})
assert(not ok and why=="expected positive" and signal.parameter=="value" and s:get(1,"score")==0)
local n=ffi.new("uint32_t[1]")
assert(s.lib.st_save(s.handle,nil,0,n)==1)
local initial=tonumber(n[0])
assert(s:submit(1,"Declare",{}))
assert(s.lib.st_save(s.handle,ffi.new("char[?]",initial),initial,n)==0 and n[0]>initial)
local before=s:save()
local branch=s:fork()
assert(not s:submit(1,"Edit",{}) and before==s:save())
assert(s:probe(1,{{command="Resolve"}})[1].ok and before==s:save())
assert(s:submit(1,"Resolve",{}) and s:get(1,"score")==9 and #s:events("Effect")==0)
assert(branch:query(1,"Depth",{})==1 and branch:save()==before)
assert(s:save()==s:replay():save())
assert(s:submit(1,"Ask",{}))
local pending=s:restore(s:save())
local other=pending:fork()
assert(pending:answer(1,pending:pending(1),0) and pending:get(1,"score")==3)
assert(#pending:events("Deferred")==0 and not pending:pending(1))
assert(other:answer(1,other:pending(1),1) and #other:events("Deferred")==1)
assert(pending:save()==pending:replay():save() and other:save()==other:replay():save())
