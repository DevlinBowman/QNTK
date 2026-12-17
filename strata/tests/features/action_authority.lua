-- Restrict content at each stage of assembly. A reusable Action can be
-- private in one game and fully published in another with no shared edits.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local S=require("lua.standard.symbols")
local engine=require("lua.strata")
local gate=S.define("Concept","Present")
local ship=S.define("Action","Ship",{public=true,present={"unit"}})
local unit=a.arg("unit")
local function dispatch(op,public)
    return R.action(op,{public=public,params="unit:ref",requires={},apply={a.set(unit,"moved",true)}})
end
local function setup(action)
    return D.compose({
        entities={{id=1},{id=2}},fields={{"moved","bool",false}},
        definitions={
            R.concept(gate,{where=function(x) return a.eq(x,a.ref(2)) end}),
            D.command("Dispatch","unit:ref",{action.invoke(unit)}),
        },
    },action)
end

local function content(book,name,permitted)
    local api=C.interface(book)
    assert((api[name]~=nil)==permitted,name.." visibility")
    assert((api[name..".allowed"]~=nil)==permitted,name.." decision visibility")
    local effect=D.ability("Test","unit:ref",{a.invoke(name,unit)})
    local valid=C.check(arg[1],book,{effect})
    assert(valid==permitted,name.." restricted call")
end

local base=setup(dispatch(ship))
content(base,"Ship",false)
local full=R.publish(base,{present=gate})
content(full,"Ship",true)
content(base,"Ship",false)
local private=R.publish(setup(dispatch(ship,false)),{present=gate})
content(private,"Ship",false)
local s=engine.open(arg[1],private)
assert(not s:submit(1,"Dispatch",{1}) and s:submit(1,"Dispatch",{2}))
assert(s:get(2,"moved")==1 and s:save()==s:replay():save())

local locked=S.define("Action","Locked",{public=false})
content(R.publish(setup(dispatch(locked,true))),"Locked",false)
assert(not pcall(D.export,D.procedure(locked,"",{})))
assert(not pcall(S.define,"Action","Typo",{public="false"}))
local foreign=S.define("Action","Ship")
local function extra(name)
    return D.compose(full,{definitions={D.command("Extra","",{a.invoke(name,a.ref(2))})}})
end
assert(engine.open(arg[1],extra("Ship")):submit(1,"Extra",{}))
assert(engine.open(arg[1],extra(ship)):submit(1,"Extra",{}))
local ok,why=pcall(engine.open,arg[1],extra(foreign))
assert(not ok and tostring(why):find("Ship",1,true))
assert(not pcall(function() S.catalog():compile(extra(foreign)) end))

-- A preview can cross the same boundary without invoking the procedure.
local preview=D.compose(full,{definitions={
    D.query("Preview","unit:ref","bool",dispatch(foreign).allowed(unit)),
}})
assert(not pcall(engine.open,arg[1],preview))
assert(not pcall(function() S.catalog():compile(preview) end))

-- A generated decision keeps its owning declaration through a binding
-- scope and still invokes the private query rather than the action.
local function linkedDecision()
    local graph=S.catalog()
    local view=S.define("Action","Inspect")
    local preview=dispatch(ship).allowed(a.ref(2))
    local check=graph:action(view,{inputs={},requires={{"eligible",preview}},apply={}})
    local game=graph:compile(D.compose(full,check))
    local state=engine.open(arg[1],game)
    assert(state:query(1,"Inspect.allowed",{})==1 and state:get(2,"moved")==0)
    local links=S.describe(state,view).uses
    assert(#links==1 and links[1].id==ship.id)
end
linkedDecision()

-- Catalog links record the same operations for string and typed calls.
-- An unrelated local with the same spelling must not produce a use.
local function command(label,ref)
    return D.command(label,"",{
        a.let("Ship",1),a.discard(a.attempt(ref,a.ref(2))),a.queue(a.actor(),ref,a.ref(2)),
    })
end
local linked=S.catalog():compile(D.compose(full,{definitions={
    command("Typed",ship),command("Named","Ship"),D.command("Local","",{a.let("Ship",1)}),
}}))
local session=engine.open(arg[1],linked)
for _,label in ipairs({"Typed","Named"}) do
    local row=S.describe(session,"Command."..label)
    assert(#row.uses==2 and row.uses[1].site=="attempt" and row.uses[2].site=="queue")
    assert(row.uses[1].id==ship.id and row.uses[2].id==ship.id)
end
assert(not linked.records.Symbol["Command.Local"])
