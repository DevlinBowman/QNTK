-- An expansion gets a public vocabulary and actionable failures. Checking it
-- must leave the trusted declarations and subsequent readers unchanged.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local Content=require("lua.standard.content")
local P=require("lua.prose")
local C=require("tests.contracts.check")
local lib=arg[1]
local name=require("lua.symbol").define("Action","Deliver")
local changed,why=pcall(function() name.name="Secret" end)
C.equal("immutable authoring handle",changed,false)
assert(why:find("immutable declaration",1,true))
local book={entities={{id=1}},definitions={
    D.procedure("Secret","",{}),
    D.export(D.procedure(name,"to:ref",{})),
    D.export(D.procedure("Accept","",{})),
}}
local function factory() return book end
local ok,errors=Content.check(lib,factory,function(api)
    if api.Optional then return {} end
    return D.ability("Forged","",{api.Secret()})
end)
C.equal("factory rejected",ok,false)
C.equal("factory issue",errors[1].code,"compile.authoring")
C.list("missing public names",errors[1].unpublished,{"Optional","Secret"})
assert(Content.check(lib,factory,function(api)
    C.equal("private access",api.Secret,nil)
    return D.ability("Send","to:ref",{api.Deliver{to=a.arg("to")}})
end))
local evidence=P.new({definitions={
    D.export(R.concept("Station",{where=function() return true end})),
    D.context(D.fact("Arrived","place:ref"),{place={concept="Station",role="subject",resolution="stop"}}),
}})
local function at(concept)
    return evidence:evidence("Arrived","resolution",{type="ref",concepts={concept}},"subject")
end
C.equal("matching concept",assert(at("Station")).name,"stop")
C.equal("foreign concept",at("Passenger"),nil)
local collision=P.new(book,{aliases={ref={East={"dock"},West={"dock"}}}})
local hits=collision.lookup("  DOCK ","ref")
C.equal("alias alternatives",#hits,2)
C.equal("alias order",hits[1].name,"East")
hits[1].name="Changed"
C.equal("detached lookup",collision.lookup("dock","ref")[1].name,"East")
local parsed,reason=collision:parse("Deliver to dock")
C.equal("ambiguous expansion",parsed,nil)
assert(reason:find("East or West",1,true))
local reader=P.new(book)
local forms=reader:forms()
C.list("public forms",forms,{"Accept","Deliver to {to}"})
forms[1]="Secret"
C.list("detached forms",reader:forms("Action"),{"Accept","Deliver to {to}"})
C.list("unknown grammar",reader:forms("Missing"),{})
C.equal("factory isolation",#book.definitions,3)

local action=R.action("Pass",{params="to:ref",apply={},requires={
    {"reachable",relation="Neighbor",origin=a.actor(),parameter="to"},
}})
local valid,issues=require("lua.strata").check(lib,D.compose(book,action))
C.equal("missing relation",valid,false)
local issue=issues[1]
C.equal("diagnostic role",issue.role,"relation")
C.equal("missing dependency",issue.constraint,"Neighbor")
C.equal("authored action",issue.action,"Pass")
C.equal("authored requirement",issue.requirement,"reachable")
C.equal("authored parameter",issue.parameter,"to")
assert(issue.hint:find("origin:ref subject:ref",1,true))
