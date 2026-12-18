-- Preserve the correspondence between bindings and their frozen reference
-- values across filtering, permutation and repeated requests.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local one,two,three=a.ref(1),a.ref(2),a.ref(3)
local keys=a.list(one,two,three)
local owners=a.map_refs(keys,"key",a.get(a.var("key"),"owner"))
local entities={{id=1,owner=2},{id=2,owner=1},{id=3,owner=2}}
local function reject(name,value)
    return D.command(name,"",{a.set(one,"owner",one),a.discard(value)})
end
local book={
    fields={{"owner","ref",1}},entities=entities,
    definitions={
        D.query("Mapped","","list",owners),
        D.query("Matching","","list",a.select_by(keys,owners,two)),
        D.query("Reordered","","list",a.align(keys,owners,a.list(two,three,two,one))),
        D.query("Empty","","list",a.map_refs(a.empty(),"item",a.var("item"))),
        D.query("Roster","","list",a.map_refs(a.work_items(),"job",a.owner_at(a.var("job")))),
        D.procedure("Task","",{}),
        D.command("Start","",{a.queue(one,"Task"),a.queue(two,"Task"),a.queue(one,"Task")}),
        reject("Duplicate",a.align(a.list(one,one),a.list(two,three),a.list(one))),
        reject("Missing",a.align(a.list(one),a.list(two),a.list(three))),
        reject("Short",a.align(keys,a.list(one),keys)),
        reject("Long",a.select_by(a.list(one),owners,two)),
    },
}
local s=S.open(arg[1],book)
local function expect(query,answers)
    assert(table.concat(s:query_items(1,query,{}),",")==answers,query)
end
expect("Mapped","2,1,2")
expect("Matching","1,3")
expect("Reordered","1,2,1,2")
expect("Empty","")
expect("Roster","")
assert(s:submit(1,"Start",{}))
expect("Roster","1,2,1")
local before=s:save()
for name,message in pairs({Duplicate="duplicate mapping key",Missing="missing mapping key",
    Short="unequal column lengths",Long="unequal column lengths"}) do
    local ok,reason=s:submit(1,name,{})
    assert(not ok and reason==message and before==s:save(),tostring(reason))
end
local function invalid(value,why)
    local expression=a.map_refs(keys,"item",value)
    local program=D.command("Invalid","",{a.discard(expression)})
    local ok,reason=pcall(S.open,arg[1],{fields=book.fields,entities=entities,definitions={program}})
    assert(not ok and reason:find(why,1,true),tostring(reason))
end
invalid(1,"operand type mismatch")
invalid(a.create(),"read only program")
