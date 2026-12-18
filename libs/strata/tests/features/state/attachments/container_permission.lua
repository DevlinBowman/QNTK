-- Mounting a component and admitting it to a locker share one reservation
-- scope. A preview must neither double-count a key nor consume it.
local S=require("lua.standard")
local engine=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local W=S.Bindings
local group=S.Definitions()
local any=group:concept("Piece",{where=function() return true end})
local gate=S.Symbols.define("Permission","Key")
local locker=group:zone("Locker",{owner=any,accepts=any,requires={add={
    {"key",permission=gate},{"host",a.eq(a.arg("owner"),a.ref(2))},
}}})
local function game(extra)
    local link=S.Attachment.define("Gear",{unbound=1,member="part",container={zone=locker},
        attach={requires=extra}})
    local mount=link.attach(a.ref(3),a.arg("vehicle"))
    local book=D.compose({entities={{id=1},{id=2},{id=3},{id=4}},definitions={
        D.command("Issue","",{a.discard(a.invoke("Bind",1,a.actor(),a.ref(3),1,1,0))}),
        D.query("Keys","","int",a.count(W.match(1,a.ref(3),"key"))),
        D.command("Mount","vehicle:ref",{mount}),
        D.command("Abort","vehicle:ref",{mount,a.guard(false,"abort")}),
    }},W.library(1),group:library(),link,R.permission(gate,"owner:ref member:ref"))
    local passes=W.match(1,a.arg("member"),"key")
    if extra then
        local member=a.arg("member")
        passes=W.match(1,a.ref(3),"key")
        passes=a.filter(passes,"pass",a.either(a.eq(member,a.ref(2)),a.eq(member,a.ref(3))))
    end
    local granted=R.extend(book,gate,{Pass={priority=1,bindings=passes}})
    return engine.open(arg[1],S.Symbols.catalog():compile(granted))
end

local function prove(extra)
    local s=game(extra)
    assert(s:submit(1,"Issue",{}))
    local saved=s:save()
    assert(s:query(1,"Gear.attach.allowed",{3,4})==0)
    assert(not s:submit(1,"Mount",{4}) and s:save()==saved)
    if extra then
        assert(s:query(1,"Gear.attach.allowed",{3,2})==0,"key reserved twice")
        assert(not s:submit(1,"Mount",{2}) and s:save()==saved)
        assert(s:submit(1,"Issue",{}))
    end
    saved=s:save()
    assert(s:query(1,"Gear.attach.allowed",{3,2})==1 and s:save()==saved)
    assert(not s:submit(1,"Abort",{2}) and s:save()==saved)
    s=s:restore(saved)
    assert(s:submit(1,"Mount",{2}) and s:query(1,"Locker.contains",{2,3})==1)
    local uses=R.explain(s,s:events("Gear.attached")[1],gate)
    assert(#uses==(extra and 2 or 1),"missing key charge")
    local _,_,owner=s:inputsAt(uses[1].use)
    assert(owner==gate.id)
    local selected=s:inputsAt(uses[1].source,"Key.grant.Pass")
    assert(selected.owner==2 and selected.member==3)
    assert(s:query(1,"Keys",{})==0)
    if extra then assert(uses[1].binding~=uses[2].binding) end
    assert(#s:events("Locker.add")==0 and s:save()==s:replay():save())
end
-- A locker with a more permissive contract cannot donate checks to a
-- different installed locker that happens to have the same name.
local other=S.Definitions()
local namesake=other:zone("Locker",{owner=any,accepts=any})
local impostor=S.Attachment.define("Gear",{unbound=1,container={zone=namesake}})
local wrong=D.compose({entities={{id=1},{id=2},{id=3}}},group:library(),impostor,
    R.permission(gate,"owner:ref member:ref"))
local ok,why=pcall(engine.open,arg[1],wrong)
assert(not ok and tostring(why):find("foreign declaration Action.Locker.add",1,true),tostring(why))
assert(not pcall(function() S.Symbols.catalog():compile(wrong) end))

prove()
prove({{"assembly",permission=gate}})
