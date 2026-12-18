-- A component and its locker require two grants. Expiration during a
-- decision must change the eventual charge, never the prior evidence.
local S=require("lua.standard")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local W=S.Bindings
local defs=S.Definitions()
local any=defs:concept("Piece",{where=function() return true end})
local gate=S.Symbols.define("Permission","Key")
local bin=defs:zone("Bin",{owner=any,accepts=any,capacity=2,requires={add={{"access",permission=gate}}}})
local link=S.Attachment.define("Mount",{unbound=1,container={zone=bin},attach={
    requires={{"fit",permission=gate}},
}})
local owner,host,part=a.ref(1),a.ref(2),a.ref(3)
local function grant(kind)
    return a.invoke("Bind",kind,host,owner,a.arg("n"),kind,0)
end
local function consent()
    return a.guard(a.eq(a.prompt("agree",owner,0,1),1),"declined")
end
local book=S.compose({
    entities={{id=1},{id=2},{id=3},{id=4}},
    definitions={
        D.command("Issue","n:int",{},"ref",grant(1)),
        D.command("Reserve","n:int",{},"ref",grant(2)),
        D.command("Fit","",{link.attach(part,host)}),
        D.command("Abort","",{link.attach(part,host),a.guard(false,"abort")}),
        D.command("Check","",{
            a.guard(link.allowed.attach(part,host),"unavailable"),consent(),link.attach(part,host),
        }),
        D.interrupt("ExpireNow","scope:int",{a.invoke("Expire",a.arg("scope"))}),
        D.command("Recall","",{
            a.let("before",a.cursor()),consent(),link.releaseHosts(a.list(host,host),a.var("before")),
        }),
        D.interrupt("Rebind","",{link.detach(part),link.attach(part,host)}),
        D.query("Grants","kind:int","list",W.match(a.arg("kind"),owner,"key")),
    },
},W.library(1),defs:library(),link,R.permission(gate,"owner:ref member:ref"))
local grants=R.extend(book,gate,{
    Spare={priority=2,bindings=W.match(2,owner,"spare")},
    Regular={priority=1,bindings=W.match(1,owner,"regular")},
})
local base=require("lua.strata").open(arg[1],S.Symbols.catalog():compile(grants))

local function verify(s,event,regular,n,first,second)
    local charges=R.explain(s,event,gate)
    C.equal("two charges",#charges,2)
    for i,expected in ipairs({first,second}) do
        local row=charges[i]
        local kind=expected==regular and 1 or 2
        C.equal("grant priority",row.binding,expected)
        C.equal("grant name",row.grant,kind==1 and "Key.grant.Regular" or "Key.grant.Spare")
        C.equal("grant provider",row.provider,2)
        C.equal("historical uses",row.uses,kind==1 and n or 2)
        C.equal("grant holder",row.holder,1)
        C.equal("expiration scope",row.untilScope,kind)
    end
end

local function prepare(n)
    local s=base:fork()
    local regular=assert(s:submit(1,"Issue",{n}))
    C.equal("multi-use admission",s:query(1,"Mount.attach.allowed",{3,2}),n==1 and 0 or 1)
    local spare=assert(s:submit(1,"Reserve",{2}))
    C.command(s,1,"Abort",{},"abort")
    assert(s:submit(1,"Check",{}))
    return C.recover(s),regular,spare
end

local function exercise(n,expired)
    local s,regular,spare=prepare(n)
    if expired>0 then assert(s:submit(1,"ExpireNow",{expired})) end
    local saved=s:save()
    local ok,why=s:answer(1,s:pending(1),1)
    if expired==2 and n==1 then
        C.equal("lost permission",ok,nil)
        C.equal("missing second grant",why,"Mount.attach.check.fit")
        C.unchanged("denied charge",s,saved)
        return
    end
    assert(ok,why)
    local first=expired==1 and spare or regular
    local second=(expired==1 or n==1) and spare or regular
    verify(C.recover(s),s:events("Mount.attached")[1],regular,n,first,second)
    C.list("placement",s:query_items(1,"Bin.members",{2}),{3})
    local rest=n==0 or n>2
    C.list("regular balance",s:query_items(1,"Grants",{1}),expired~=1 and rest and {regular} or {})
    local left=(first==spare and 1 or 0)+(second==spare and 1 or 0)
    C.list("spare balance",s:query_items(1,"Grants",{2}),expired~=2 and left<2 and {spare} or {})
end

for _,n in ipairs({2,1,0,3}) do for expired=0,2 do exercise(n,expired) end end
local s,regular,spare=prepare(2)
assert(s:answer(1,s:pending(1),1))
assert(s:submit(1,"Recall",{}))
local stale=s:pending(1)
assert(s:submit(2,"Rebind",{}))
s=C.recover(s)
local saved=s:save()
C.equal("old prompt",s:answer(1,stale,1)~=nil,false)
C.unchanged("stale recall",s,saved)
assert(s:answer(1,s:pending(1),1))
local events=s:events("Mount.attached")
C.equal("new binding",s:query(1,"Mount.binding",{3}),events[2])
C.list("renewed placement",s:query_items(1,"Bin.members",{2}),{3})
verify(s,events[1],regular,2,regular,regular)
verify(C.recover(s),events[2],regular,2,spare,spare)
