-- Absence is a value only for optional references. A supplied reference keeps
-- the same validation, viewer classification and retirement rules as a required one.
local Session=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local input=a.arg("part")
local params="part:optional_ref"
local player=a.ref(1)

local function fixture()
    return {
        entities={{id=1},{id=2}},
        fields={{"stored","optional_ref",0}},
        definitions={
            D.command("Store",params,{a.set(player,"stored",input)}),
            D.command("Supply","part:ref",{a.set(player,"stored",a.some_ref(input))}),
            D.command("Clear","",{a.set(player,"stored",a.no_ref())}),
            D.query("Stored","","optional_ref",a.get(player,"stored")),
            D.query("Items","","list",a.ref_items(a.get(player,"stored"))),
            D.command("Queue",params,{},"event",a.enqueue(player,"Use",input)),
            D.command("Finish","work:event",{a.resolve_at(a.arg("work"))}),
            D.procedure("Use",params,{a.set(player,"stored",input)}),
            D.command("Retire","part:ref",{a.retire(input)}),
        },
    }
end

local s=Session.open(arg[1],fixture())
assert(s:projection_kind("Stored",true)=="entity" and s:projection_kind("stored")=="entity")
local translate=require("lua.visible_references")
local function view()
    local data={value=s:query(1,"Stored",{})}
    return translate.view(data,{{key="value",kind="entity"}},function(id)
        assert(id>0)
        return "visible"
    end).value
end
assert(view()==nil and #s:query_items(1,"Items",{})==0)
local before=s:save()
assert(not s:submit(1,"Store",{99}) and not s:submit(1,"Supply",{0}) and s:save()==before)
assert(s:submit(1,"Supply",{2}) and s:query_items(1,"Items",{})[1]==2 and view()=="visible")
assert(s:submit(1,"Clear",{}) and s:submit(1,"Store",{0}) and view()==nil)
local work=assert(s:submit(1,"Queue",{2}))
s=s:restore(s:save())
assert(not s:submit(1,"Retire",{2}))
assert(s:submit(1,"Finish",{work}) and s:get(1,"stored")==2)
assert(s:submit(1,"Clear",{}))
local empty=assert(s:submit(1,"Queue",{0}))
assert(s:submit(1,"Retire",{2}) and not s:submit(1,"Store",{2}))
assert(s:submit(1,"Finish",{empty}) and view()==nil and s:save()==s:replay():save())

local invalid=fixture()
table.insert(invalid.definitions,D.query("Unsafe",params,"optional_ref",a.get(input,"stored")))
assert(not pcall(Session.open,arg[1],invalid))
