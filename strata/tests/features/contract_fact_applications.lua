-- Identical facts may belong to different authored steps, including members
-- of a simultaneous publication. Group order is independent of authorship.
local S=require("lua.standard.symbols")
local a=require("lua.author")
local D=require("lua.standard.definition")
local graph=S.catalog()
local owner=S.define("Action","Ship")
local stamp=S.define("Pattern","Stamp")
local fact=S.define("Fact","Marked")
local scope=graph:scope(owner)
local function step(site,value)
    local bind=scope:application(site,stamp)
    bind(site..".body","receipt")
    return scope:lower(value,site..".body")
end
local body={
    a.when(false,{step("unused",a.emit(fact))}),
    a.let("mark",step("kept",a.publish(fact))),
    a.together({step("right",a.emit(fact)),step("left",a.emit(fact))}),
    step("last",a.emit(fact)),a.emit(fact),
}
local book=graph:compile{entities={{id=1}},definitions={D.command(owner,"",body),D.fact(fact,"")}}
local s=require("lua.strata").open(arg[1],book)
assert(s:submit(1,"Ship",{}))
local function verify(session)
    local events=session:events("Marked")
    assert(#events==5 and not session:occurrence(events[5]).application)
    for i,site in ipairs({"kept","right","left","last"}) do
        local app=assert(session:occurrence(events[i]).application,"missing site "..site)
        assert(app.owner==owner.id and app.site==site and app.definition==stamp.id)
        assert(app.argument==site..".body.name")
    end
end
verify(s)
verify(s:fork())
verify(require("tests.contracts.check").recover(s))
verify(s:replay())

-- A valid ordinal for the same fact in this owner can still credit the
-- wrong application. The skipped first step must not inherit the last one.
local C=require("tests.contracts.check")
local Session=require("lua.strata")
local last=body[4].sourceUse
local kept=body[2].inputs[1]
body[4].sourceUse,kept.sourceUse=kept.sourceUse,last
C.rejects("invalid call site",Session.open,arg[1],book)
assert(not Session.check(arg[1],book))
body[4].sourceUse,kept.sourceUse=last,body[4].sourceUse
last.index=body[1].steps[1].sourceUse.index
C.rejects("invalid call site",Session.open,arg[1],book)
assert(not Session.check(arg[1],book))
