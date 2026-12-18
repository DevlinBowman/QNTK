-- A roster can visit the same owner twice. Flattening must preserve both
-- orders and reject oversize results without committing a partial roster.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local left,right,empty=a.ref(1),a.ref(2),a.ref(3)
local function repeatList(times)
    local refs={}
    for i=1,times do refs[i]=left end
    return a.list(unpack(refs))
end
local function combine(owners)
    return a.flat_refs(owners,"owner",a.get(a.var("owner"),"members"))
end
local function expand(n)
    return a.set(left,"members",combine(repeatList(n)))
end
local S=require("lua.standard")
local kind=S.Symbols.define("Concept","Node")
local sources=S.Symbols.define("Query","Sources",{result=kind})
local children=S.Symbols.define("Query","Children",{result=kind,anchor=kind})
local parents=S.Selection.filter("Parents",sources)
local reachable=S.Selection.filter("Reachable",parents,{via=children})
local direct=S.Symbols.define("Query","Direct",{result=kind})
local via=S.Selection.filter("Via",parents,{via=direct})
local localPool=S.Selection.filter("Local",children)
local function capacity(n)
    local items=a.get(left,"members")
    return a.selection_options(a.empty(),{{items=items,count=65536},{items=items,count=n}},true)
end
local book={fields={{"members","list",0}},entities={{id=1},{id=2},{id=3}},definitions={
    D.command("Load","",{
        a.set(left,"members",a.list(right,left,right)),
        a.set(right,"members",a.list(left,empty)),
    }),
    D.query(sources,"","list",a.list(left,empty,right,left)),
    D.query(children,"unit:ref","list",a.get(a.arg("unit"),"members")),
    D.query(direct,"unit:ref","list",a.get(a.arg("unit"),"members")),
    D.query("WithoutEndpoint","","list",via()),
    D.query("DefaultOrigin","origin:ref","list",localPool()),
    D.query("Capacity","extra:int","bool",capacity(a.arg("extra"))),
    D.query("OrderedSet","","list",reachable()),
    D.query("Includes","unit:ref","bool",reachable.matches(a.arg("unit"))),
    D.query("Repeated","","list",combine(a.list(left,empty,right,left))),
    D.query("Empty","","list",combine(a.empty())),
    D.command("Seed","",{a.set(left,"members",repeatList(16)),expand(16),expand(16)}),
    D.command("Max","",{expand(16)}),
    D.command("Overflow","",{a.set(right,"members",a.empty()),expand(17)}),
    D.query("Column","","list",a.get(left,"members")),
    D.command("Append","",{a.set(left,"members",a.append(a.get(left,"members"),left))}),
    D.query("Size","","int",a.count(a.get(left,"members"))),
}}
local s=require("lua.strata").open(arg[1],S.compose(book,reachable:build(),via:build(),localPool:build()))
C.equal("empty relation",s:query(1,"Includes",{3}),0)
assert(s:submit(1,"Load",{}))
C.list("untyped endpoint",s:query_items(1,"WithoutEndpoint",{}),{2,1,3})
C.list("implicit origin",s:query_items(1,"DefaultOrigin",{2}),{1,3})
C.list("first path order",s:query_items(1,"OrderedSet",{}),{2,1,3})
C.equal("other parent",s:query(1,"Includes",{3}),1)
C.list("preserve nested order",s:query_items(1,"Repeated",{}),{2,1,2,1,3,2,1,2})
C.list("empty outer list",s:query_items(1,"Empty",{}),{})
assert(s:submit(1,"Seed",{}))
C.equal("seed capacity",s:query(1,"Size",{}),4096)
local before=s:save()
local ok,why=s:submit(1,"Overflow",{})
C.equal("collection overflow",ok,nil)
C.equal("collection bound",why,"collection limit")
C.unchanged("overflow rollback",s,before)
C.command(s,1,"Max",{})
s=C.recover(s)
C.equal("inclusive collection bound",s:query(1,"Size",{}),65536)
local full=s:query_items(1,"Column",{})
C.equal("uncached list length",#full,65536)
C.equal("last member",full[65536],1)
C.fault(s,1,"Append",{},"collection limit")
local saved=s:save()
C.equal("duplicates at capacity",s:query(1,"Capacity",{0}),0)
local accepted,reason=pcall(s.query,s,1,"Capacity",{1})
C.equal("demand over capacity",accepted,false)
assert(reason:find("selection budget exhausted",1,true),reason)
C.unchanged("demand isolation",s,saved)
C.list("distinct bound applies after merging",s:query_items(1,"OrderedSet",{}),{1,3})
