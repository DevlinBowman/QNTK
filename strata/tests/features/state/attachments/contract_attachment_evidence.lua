-- A parameterized detach cannot be substituted by automatic release.
-- Explicit evidence must retain the old host and the caller's reason.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local unit,host=a.ref(2),a.ref(3)
local function evidence(c) return {a.arg("code"),c.previous} end
local link=S.Attachment.define("Seat",{
    field="aboard",unbound=1,follow={{field="pilot",release="owner"}},
    attach={name="Board",event="Boarded",prepare=function(c)
        return {a.set(c.member,"visits",a.add(1,a.get(c.member,"visits")))}
    end},
    detach={params="code:int",name="Exit",event="Exited",
        evidence={params="code:int old:ref",values=evidence}},
})
C.equal("explicit detach only",link.release,nil)
C.equal("explicit historical detach",link.releaseAt,nil)
local plain=S.Attachment.define("Simple",{unbound=1,detach={params=""}})
assert(plain.releaseAt and not plain.releaseHosts)
local game=S.compose({
    entities={{id=1},{id=2,owner=2,pilot=2},{id=3,pilot=3}},
    fields={{"owner","ref",1},{"pilot","ref",1},{"visits","int",0}},
    definitions={
        D.command("Enter","",{link.attach(unit,host)}),
        D.command("Leave","code:int",{link.detach(unit,a.arg("code"))}),
        D.command("Fail","",{link.attach(unit,host),a.guard(false,"cancelled")}),
    },
},link)
local s=require("lua.strata").open(arg[1],game)
C.command(s,1,"Fail",{},"cancelled")
C.command(s,1,"Enter",{})
C.equal("single preparation",s:get(2,"visits"),1)
C.equal("attached",s:get(2,"aboard"),3)
C.equal("inherited",s:get(2,"pilot"),3)
C.equal("named event",C.only(s,"Boarded").host,3)
C.command(s,1,"Leave",{17})
s=C.recover(s)
local fact=C.only(s,"Exited")
C.equal("previous host",fact.old,3)
C.equal("custom reason",fact.code,17)
C.equal("unbound",s:get(2,"aboard"),1)
C.equal("restored owner",s:get(2,"pilot"),2)
