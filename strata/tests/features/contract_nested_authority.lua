-- A nested action can consume the same permission as its caller. Each
-- explanation must select only its own use, even across a suspension.
local a=require("lua.author")
local S=require("lua.standard")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local W=S.Bindings
local one=a.ref(1)
local gate=S.Symbols.define("Permission","Access")
local function action(name,body)
    return R.action(name,{params="",requires={{"pass",permission=gate}},apply=body})
end
local book=D.compose({entities={{id=1}},definitions={
    D.fact("Outside",""),D.fact("Inside",""),
    D.command("Issue","",{a.discard(a.invoke("Bind",1,one,one,1,1,0))}),
    D.command("Run","",{a.invoke("Outer")}),
}},W.library(1),R.permission(gate,""),
    action("Outer",{a.emit("Outside"),a.invoke("Inner")}),
    action("Inner",{a.emit("Inside"),a.discard(a.prompt("go",one,0,1))}))
local granted=R.extend(book,gate,{Pass={priority=1,bindings=W.match(1,one,"key")}})
local s=require("lua.strata").open(arg[1],S.Symbols.catalog():compile(granted))
C.command(s,1,"Issue",{})
C.command(s,1,"Issue",{})
C.rejects("expected a completed action",R.explain,s,s:events("Issue")[1],gate)
assert(s:submit(1,"Run",{}))
s=C.recover(s)
local outer,inner=s:events("Outside")[1],s:events("Inside")[1]
C.rejects("expected a completed action",R.explain,s,outer,gate)
assert(s:answer(1,s:pending(1),1))
s=C.recover(s)
local left,right=R.explain(s,outer,gate),R.explain(s,inner,gate)
C.equal("outer use",#left,1)
C.equal("inner use",#right,1)
assert(left[1].binding~=right[1].binding)
C.equal("outer scope",s:context(left[1].use).action,s:context(outer).action)
C.equal("inner scope",s:context(right[1].use).action,s:context(inner).action)
