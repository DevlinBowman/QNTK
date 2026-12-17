-- A typed roster should give the same ordered candidates to a target plan,
-- a resolution choice and single-item checks, including after a controller swap.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local define,filter=S.Symbols.define,S.Selection.filter
local unit=define("Concept","Unit")
local elite=define("Concept","Elite",{extends=unit})
local roster=define("Query","Roster",{result=unit})
local allies=define("Query","Allies",{result=unit,anchor=unit})
local controller=define("Relation","Controls")
local leaders=filter("Leaders",roster,{concept=elite})
local team=filter("Team",allies,{relation=controller})
local personal=filter("Personal",allies,{origin=true,relation=controller,relativeTo="owner"})
local others=filter("Others",roster,{
    requires=function(item) return a.negate(a.eq(item,a.ref(2))) end,
    where=function(item) return a.negate(a.eq(item,a.ref(3))) end,
})
local either=filter("Either",{personal,others})
assert(not pcall(filter,"MixedResults",{personal,leaders}))
assert(not pcall(filter,"MixedAnchors",{personal,team}))
assert(not pcall(filter,"Empty",{}))
local squad=filter("Squad",leaders,{via=allies})
C.equal("narrowed type",leaders.result,elite)
C.equal("related type",squad.result,unit)
C.equal("retained type",filter("Broad",leaders,{concept=unit}).result,elite)

local plan=S.Targets.define({
    selectors={Team=team,Leaders=leaders},context="who:ref tool:ref",origin="who",source="tool",
    targets={{name="lead",selector="Leaders"},{name="ally",selector="Team",anchor="lead"}},
})
local valid,complete=plan:recheck(a.arg,a.actor())
local graph=S.Symbols.catalog()
local function question(name,selector,spec)
    local owner=define("Action",name)
    graph:declareAll({[name]=owner})
    local call=S.Selection.from(selector,"invite",spec)
    return D.command(name,"",{},"list",graph:scope(owner):lower(call,"choice"))
end
local left,right,three,four=a.ref(1),a.ref(2),a.ref(3),a.ref(4)
graph:declare(team)
graph:declare(either)
local game=graph:compile({
    entities={{id=1},{id=2,owner=2},{id=3},{id=4,owner=2}},
    fields={{"owner","ref",1},{"roster","list",0}},
    definitions={
        D.query(roster,"","list",a.list(four,right,three,left)),
        D.query(elite.name,"item:ref","bool",a.contains(a.list(left,right),a.arg("item"))),
        D.query(controller.name,"who:ref item:ref","bool",a.eq(a.arg("who"),a.get(a.arg("item"),"owner"))),
        D.query(allies,"who:ref","list",a.get(a.arg("who"),"roster")),
        D.query("Valid","who:ref tool:ref targets:list","bool",a.and_then(complete,valid)),
        D.query("Pair","first:ref second:ref","bool",
            a.invoke("Valid",four,three,a.list(a.arg("first"),a.arg("second")))),
        D.query("Test","item:ref","bool",S.Selection.candidates(personal,left,nil,a.arg("item"))),
        D.command("Prepare","",{
            a.set(left,"roster",a.list(three,right,four,left)),
            a.set(right,"roster",a.list(four,three,right)),
        }),
        D.interrupt("Swap","",{a.set(left,"owner",right)}),
        question("Invite",personal,{origin=left,minimum=1,maximum=2,order="source"}),
        question("Draw",squad,{mode="sample",count=2,order="source"}),
    },
},{chooser=a.actor(),public=true})
local s=require("lua.strata").open(arg[1],game)
C.equal("inline prerequisite",s:record("Symbol",others.id).contract.requires,true)
C.equal("inline predicate",s:record("Symbol",others.id).contract.where,true)
C.equal("union branch",s:record("Symbol",either.id).contract.any[1],personal.name)
C.command(s,1,"Prepare",{})
local function inspect(s,expected)
    local before=s:save()
    C.list("narrowed roster",s:query_items(1,leaders.items.name,{}),{2,1})
    C.list("merged roster",s:query_items(1,squad.items.name,{}),{4,3,2,1})
    C.list("owner viewpoint",s:query_items(1,personal.items.name,{1,2}),expected)
    local union=s:query_items(1,either.items.name,{1,2})
    local combined={}
    local seen={}
    for _,list in ipairs({expected,{4,1}}) do
        for _,id in ipairs(list) do
            if not seen[id] then combined[#combined+1]=id end
            seen[id]=true
        end
    end
    C.list("first source order",union,combined)
    for id=1,4 do
        C.equal("union membership",s:query(1,either.matches.name,{1,2,id}),seen[id] and 1 or 0)
    end
    for i=1,4 do
        local wanted=i==expected[1] or i==expected[2] or i==expected[3]
        C.equal("membership agreement",s:query(1,"Test",{i}),wanted and 1 or 0)
    end
    C.unchanged("pure selectors",s,before)
end
inspect(s,{3,1})
for leader=1,4 do
    for member=1,4 do
        local ok=leader==1 and (member==1 or member==3) or leader==2 and (member==2 or member==4)
        C.equal("anchor agreement",s:query(1,"Pair",{leader,member}),ok and 1 or 0)
    end
end
local sampled=s:fork()
local ids=sampled:items(assert(sampled:submit(1,"Draw",{})))
C.equal("sample size",#ids,2)
C.equal("sample source order",ids[1]>ids[2] and ids[2]>=1 and ids[1]<=4,true)
C.recover(sampled)
assert(s:submit(1,"Invite",{}))
assert(s:answer(1,s:pending(1),2))
s=C.recover(s)
C.list("resolution candidates",s:pending(1).choices,{3,1})
local branch=s:fork()
assert(branch:submit(1,"Swap",{}))
inspect(branch,{2,4,1})
local before=branch:save()
local ok,why=branch:answer(1,branch:pending(1),3)
C.equal("stale answer",ok,nil)
C.equal("stale owner",why,"selection invalidated")
C.unchanged("failed pick",branch,before)
assert(s:answer(1,s:pending(1),1))
C.list("unpicked candidate",s:pending(1).choices,{3})
local picked=assert(s:answer(1,s:pending(1),3))
C.list("source sorted answer",s:items(picked),{3,1})
C.recover(s)
s=C.recover(branch)
inspect(s,{2,4,1})
assert(s:answer(1,s:pending(1),1))
C.list("refreshed candidates",s:pending(1).choices,{2,4})
local result=assert(s:answer(1,s:pending(1),4))
C.list("live source order",s:items(result),{4,1})
C.recover(s)
