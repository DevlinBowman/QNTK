-- A library branch may hold volumes, never other branches. The same symbolic
-- definitions govern admission, viewer visibility and reverse lookup.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
-- Standalone symbols and compound declarations compose in the given order.
local function composition()
    local first=S.Symbols.executable("Query","First",{build=function(self)
        return D.query(self,"","int",1)
    end})
    local pair=S.Symbols.executable("Library","Pair",{build=function()
        return {definitions={D.query("Second","","int",2),D.query("Third","","int",3)}}
    end})
    local combined=S.compose(first,pair)
    assert(#combined.definitions==3 and combined.definitions[1].declaration==first)
    assert(combined.definitions[2].name=="Second" and combined.definitions[3].name=="Third")
    assert(not pcall(S.compose,S.Symbols.define("Query","Missing")))
    local bad=S.Symbols.executable("Library","Empty",{build=function() return {} end})
    assert(not pcall(S.compose,{},bad))
end
composition()

local definitions=S.Definitions()
local volume=definitions:field("volume","bool",false)
local Branch=definitions:participants("Branch",{seats={1,2}})
local Volume=definitions:concept("Volume",{where=function(item) return a.get(item,volume) end})
local Shelf=definitions:zone("shelf",{owner=Branch,accepts=Volume,visibility="self",capacity=1})
local Mine=definitions:viewerList("MyShelf",Shelf)
local graph=S.Symbols.catalog()
definitions:declare(graph)
local store=S.Symbols.define("Action","Store",{inputs={Volume}})
local program=D.procedure(store,"item:ref",{
    Shelf.add(a.actor(),a.arg("item")),
    a.guard(a.has_member(Shelf,a.actor(),a.arg("item")),"missing book"),
})
local parts={definitions={program,D.command("Return","item:ref",{a.invoke(store,a.arg("item"))})}}
graph:programs(parts)
local spec=S.compose({
    entities={{id=1},{id=2},{id=3,volume=true},{id=4,volume=true}},
    records=graph:records(),
},definitions:library(),parts)
local s=Session.open(arg[1],spec)
local before=s:save()
assert(not s:submit(1,"Return",{2}) and not s:submit(3,"Return",{4}) and s:save()==before)
assert(s:submit(1,"Return",{3}))
assert(not s:submit(2,"Return",{3}) and not s:submit(1,"Return",{4}))
assert(s:query_items(1,Mine.name,{})[1]==3 and #s:query_items(2,Mine.name,{})==0)
assert(s:project(1,1,Shelf.name) and not s:project(2,1,Shelf.name))
local row=S.Symbols.describe(s,Shelf)
assert(row.contract.owner=="Branch" and row.contract.accepts=="Volume" and row.contract.capacity==1)
assert(S.Symbols.usedBy(s,volume)[1].id==Volume.id)
local uses=S.Symbols.usedBy(s,Shelf)
assert(uses[1].id==Mine.id and uses[2].id==store.id and uses[2].site=="has_member")
assert(s:replay():save()==s:save())
assert(not pcall(function() definitions:zone("bad",{owner=Branch,accepts=Shelf}) end))
assert(not pcall(function() definitions:field("volume","bool",false) end))
assert(not pcall(D.query,store,"","bool",true))

-- A second declaration with the same names cannot supply a decision,
-- action, participant restriction or view to the installed branch.
local other=S.Definitions()
local office=other:participants("Branch",{seats={1}})
local box=other:zone("shelf",{owner=office,accepts=Volume})
local function reject(call)
    local foreign=S.compose({entities=spec.entities,definitions={D.command("Foreign","",{call})}},definitions:library())
    local ok,reason=pcall(Session.open,arg[1],foreign)
    assert(not ok and tostring(reason):find("foreign declaration",1,true),tostring(reason))
    assert(not pcall(function() S.Symbols.catalog():compile(foreign) end))
end
reject(box.add(a.actor(),a.ref(3)))
reject(a.discard(box.add:build().allowed(a.actor(),a.ref(3))))
reject(a.discard(box.members(a.actor())))
reject(a.discard(office(a.actor())))
reject(a.discard(other:viewerList("MyShelf",box)()))
local executable=S.Symbols.executable
local permission=executable("Permission","Access",{
    build=function(self) return require("lua.standard.rulebook").permission(self,"") end,
})
local foreign=S.Symbols.define("Permission","Access")
assert(not pcall(require("lua.standard.rulebook").extend,permission:build(),foreign,{}))
assert(not pcall(executable,"Action","Blank",{}))
assert(not pcall(executable,"Action","Invalid",{build=function() end,call=true}))

require("tests.support.grid_zone")(arg[1])

-- Publish a derived quantity to authors without publishing its source list.
local queries=S.Definitions()
local items=queries:query("Volumes","","list",a.list(a.ref(1)))
local size=queries:query("Size","","int",a.count(items()),{public=true})
local library=queries:library()
local api=require("lua.standard.content").interface(library)
assert(api.Size and not api.Volumes)
local count=Session.open(arg[1],S.compose({entities={{id=1}}},library))
assert(count:query(1,size.name,{})==1)
assert(not pcall(function() queries:query("Typo","","int",0,{publc=true}) end))
