-- Audit a declared predicate through normal and compact program selection.
-- A helper may wrap the predicate, but removing it in replay changes legality.
local S=require("lua.standard.symbols")
local a=require("lua.author")
local D=require("lua.standard.definition")
local Session=require("lua.strata")
local permit=S.executable("Condition","Permit",{
    build=function(_,id) return a.eq(a.actor(),a.ref(id)) end,
})
local task=S.define("Action","Task")
local owner=S.define("Action","Run",{stage={definition=task,requires=permit}})
local graph=S.catalog()
local scope=graph:scope(owner)
scope:application("stage",task)("stage","execute")
local derive=scope:arguments("stage",1)
local predicate=scope:lower(derive("requires"),"stage")
local guard=a.guard(a.both(true,predicate),"restricted")
local command=D.command(owner,"",{guard})
local function compile()
    return graph:compile{entities={{id=1},{id=2}},definitions={command}}
end

command.reduction={body={a.finish()}}
local ok,why=pcall(compile)
assert(not ok and tostring(why):find("Action.Run.stage.requires in compact Run",1,true),tostring(why))
command.reduction={body={a.guard(predicate,"restricted"),a.finish()}}
local book=compile()
for _,mode in ipairs({"inspection","replay"}) do
    book.history={mode=mode}
    local session=Session.open(arg[1],book)
    local before=session:save()
    assert(not session:submit(2,"Run",{}) and session:save()==before)
    assert(session:submit(1,"Run",{}))
    local restored=session:restore(session:save())
    assert(S.usedBy(restored,permit)[1].site=="stage.requires")
end

predicate.applicationFields=nil
assert(not pcall(Session.open,arg[1],book))
