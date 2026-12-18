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

-- Output checks also work without QNTK or an input declaration. The
-- assembler can consume a predicate inside a new guard and add its own step.
local function standalone(drop)
    local worker=S.define("Action","Worker")
    local host=S.define("Action","Operate")
    local graph=S.catalog()
    local scope=graph:scope(host)
    scope:application("perform",worker)("perform","body")
    scope:arguments("perform")
    local part=scope:outputs("perform",{allowed=a.eq(a.actor(),a.ref(1))})
    local check=drop=="predicate" and true or part.allowed
    local result=scope:lower({a.guard(check,"wrong actor"),a.set(a.actor(),"score",1)},"perform")
    if drop=="write" then result[2]=nil end
    return graph:compile {
        entities={{id=1},{id=2}},fields={{"score","int",0}},
        definitions={D.command(host,"",result)},
    }
end
for _,name in ipairs({"predicate","write"}) do
    local ok,issues=Session.check(arg[1],function() return standalone(name) end)
    local issue=issues[1]
    assert(not ok and issue.application.definition=="Action.Worker")
    assert(issue.parameter==(name=="predicate" and "output.allowed" or "result.2"),issue.message)
end
local enabled=Session.open(arg[1],standalone())
assert(not enabled:submit(2,"Operate",{}) and enabled:get(2,"score")==0)
assert(enabled:submit(1,"Operate",{}) and enabled:get(1,"score")==1)
