-- A name may resolve within its catalog, but a same-named foreign handle
-- must not claim a binding. Exercise admission before generating native code.
local S=require("lua.standard")
local C=require("tests.contracts.check")
local a=require("lua.author")
local T,Q=S.Targets,S.Selection
local define=S.Symbols.define
local member=define("Concept","Member")
local leader=define("Concept","Leader",{extends=member})
local place=define("Concept","Place")
local roster=define("Query","Roster",{result=member})
local children=define("Query","Children",{result=member,anchor=member})
local locations=define("Query","Places",{result=place})
local all=Q.filter("All",roster)
local team=Q.filter("Team",children)
local terrain=Q.filter("Terrain",locations)
local narrow=Q.filter("Lead",roster,{concept=leader})
local known={All=all,Team=team,Terrain=terrain,Lead=narrow}
local function rejects(fragment,fn,...)
    local ok,why=pcall(fn,...)
    C.equal("reject "..fragment,ok,false)
    assert(why:find(fragment,1,true),why)
end

local function paths()
    local anchor="expected an anchored source query"
    rejects(anchor,Q.filter,"A",roster,{origin=true})
    rejects(anchor,Q.filter,"A",children,{origin=false})
    rejects(anchor,Q.filter,"A",team,{origin=true})
    rejects("relativeTo requires",Q.filter,"A",roster,{relativeTo="seat"})
    rejects("expected an ordered relationship",Q.filter,"A",all,{via=define("Query","Scalar")})
    rejects("relationship does not accept",Q.filter,"A",terrain,{via=children})
    rejects("expected a concept",Q.filter,"A",all,{concept=children})
    C.equal("inherit relationship",Q.filter("Via",narrow,{via=children}).result,member)
end

local function linking()
    local graph=S.Symbols.catalog{selectors=known}
    local scope=graph:scope(define("Action","Assign"))
    local foreign=Q.filter("All",roster)
    rejects("unknown target selector",T.link,scope,T.bind("subject",foreign),known)
    rejects("unknown target selector",T.link,scope,T.bind("subject",foreign))
    rejects("unknown target selector",T.link,scope,T.bind("subject",foreign),{All=foreign})
    rejects("unknown target selector",T.define,{selectors=known,targets={T.bind("subject",foreign)}})
    rejects("unsupported target field",T.define,{targets={T.bind("subject",all,{exlude="other"})}})
    local wrong=S.Symbols.binding("subject",place,{selector=all})
    rejects("invalid binding type",T.define,{targets={wrong}})
    local parent=T.link(scope,{name="subject",selector="Lead"},known)
    C.equal("local name",parent.selector,"Lead")
    local impostor=T.bind("subject",narrow)
    rejects("foreign binding",T.link,scope,T.bind("bad",team,{anchor=impostor}),known)
    local child=T.link(scope,{name="child",selector="Team",anchor="subject"},known)
    C.equal("earlier local",child.anchor,"subject")
    local plan=T.define{selectors=known,targets={parent,child}}
    C.equal("resolved anchor",plan.entities[2].anchor,"subject")
    rejects("foreign selector",scope.lower,scope,Q.from(foreign,"pick"),"pick")
    C.equal("declared selector",scope:lower(Q.from(all,"pick"),"pick").name,"Select.All.pick")
end

local function plans()
    local one=T.bind("lead",narrow)
    local two=T.bind("lead",narrow)
    rejects("earlier entity target",T.define,{targets={one,T.bind("ally",team,{anchor=two})}})
    rejects("requires a previous Member",T.define,{targets={
        T.bind("zone",terrain),T.bind("other",team,{anchor="zone"})}})
    rejects("invalid input name",T.define,{targets={{name="two words",selector=all}}})
    rejects("unknown target source",T.define,{source="missing"})
    rejects("unknown target origin",T.define,{origin="missing"})
    rejects("duplicate input",T.define,{reserved={"lead"},targets={one}})
    rejects("missing capture c",T.define,{captures={{name="c",type="ref"}}})
    for _,capture in ipairs({{name="1"},{name="a",type=1},{name="b",type="bad type"}}) do
        rejects("invalid",T.define,{captures={capture}})
    end
end

local function questions()
    local jobs=define("Selector","Jobs",{work=true})
    rejects("invalid pending selection mode",Q.from,jobs,"job",{mode="sample"})
    for _,bad in ipairs({{count=1},{minimum=1},{maximum=1},{order="source"}}) do
        rejects("expected one pending occurrence",Q.from,jobs,"job",bad)
    end
    rejects("invalid Select",Q.from,all,"bad name")
    rejects("selector has no source",Q.from,all,"pick",{source=a.actor()})
    rejects("choose a range",Q.from,all,"pick",{count=1,maximum=2})
    rejects("expected selection bounds",Q.from,all,"pick",{minimum=1})
    rejects("expected selection bounds",Q.from,all,"pick",{maximum=2})
end
paths()
linking()
plans()
questions()
