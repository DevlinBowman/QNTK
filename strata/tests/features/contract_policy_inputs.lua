-- Pin refusal to the owner of each policy before generated code reaches
-- the compiler. Optional parameters must preserve defaults on valid inputs.
local S=require("lua.standard")
local a=require("lua.author")
local C=require("tests.contracts.check")
local R=S.Rulebook or require("lua.standard.rulebook")
C.rejects("permission requires an action",R.assessment,"Test","",{{"allowed",permission="Use"}})
C.rejects("permission requires an action",R.assessment,"Inherited","",{{"linked",bound={permission="Use"}}})
local one=a.ref(1)
local P=S.Payment
local offers=P.offers({})
C.rejects("invalid or duplicate method",offers.Methods,{{id="",costs={}}})
C.rejects("invalid payment name",offers.Payment,"bad name",one,one,{})
C.rejects("expected payment source and payer",offers.Payment,"Fee",one,nil,{})
C.rejects("account supplies its own",P.Resource,{resource={},boundary=one})
for _,n in ipairs({-1,1.5,"1"}) do
    C.rejects("invalid payment minimum",P.Resource,{amount=1,minimum=n})
end
C.rejects("expected costs and adjustment",P.pricing,"Fees",{costs={"Fee"},adjust=1})
C.rejects("invalid or duplicate method",offers.Methods,{{id=1}})
C.rejects("invalid payment name",offers.Payment,1,one,one,{})
C.rejects("expected payment source and payer",offers.Payment,"Fee",nil,one,{})
C.rejects("account supplies its own",P.Resource,{resource={},operation="Spend"})
C.rejects("expected costs and adjustment",P.pricing,"Fees",{costs={}})
local T=S.Timing
C.rejects("invalid replacement name",T.replacements,1,{})
C.rejects("expected chooser",T.replacements,"Swap",{})
C.rejects("invalid replacement name",T.replacements,"?",{})
C.rejects("expected chooser",T.replacements,"Swap",{chooser=one})
C.rejects("expected chooser",T.replacements,"Swap",{chooser=one,bindings={},key=1})
for _,limit in ipairs({1.5,-1,65537,"9"}) do
    C.rejects("invalid drain limit",S.Prefabs.queue,"Batch",{limit=limit})
end
for _,tiers in ipairs({false,{},{{}},{1}}) do
    local msg=type(tiers)=="table" and #tiers>0 and "nonempty resolution tier" or "at least one tier"
    C.rejects(msg,R.resolution,"Settle",{tiers=tiers or 1})
end
C.rejects("expected resolution receipt name",R.resolution,"Settle",{started=""})
C.rejects("requires list zones",S.Prefabs.deal,"Draw",{source={grid=true},destination={}})
local function badDeal(target)
    local source={name="A",field="list",entered="Got",left="Left"}
    return S.Prefabs.deal("Draw",{source=source,destination=target})
end
C.rejects("requires list zones",badDeal,{grid=true})
C.rejects("requires distinct zones",badDeal,{name="B",field="list",entered="In",left="Out"})
C.rejects("requires distinct zones",badDeal,{name="A",field="other",entered="In",left="Out"})
C.rejects("conflicting history bounds",S.History.query,"Since","",{event="In",during={},since=a.opening()})
C.rejects("conflicting history bounds",S.History.query,"Since","",{event="In",during={},through=a.cursor()})
C.rejects("ambiguous takeback field",S.Takeback.scope,"Move",{
    changes={{subject=one,orders={"line","line"}}},
})
C.rejects("wrong presence field type",S.Presence.define,"Unit",{entry=S.Definitions():field("n","int",0)})
for _,effect in ipairs({{kind="procedure"},{kind="ability",result="bool"}}) do
    C.rejects("expected void Ability",S.Program.define,"Book",{effect})
end
local work=S.Pending.define("Work")
C.equal("default order",work.records.Pending.Work.order,"newest")
local exposed=S.Pending.define("Exposed",{public=true})
C.equal("public depth",exposed.definitions[1].exported,true)
C.equal("public pending",exposed.definitions[2].exported,true)
C.rejects("ambiguous takeback field",S.Takeback.scope,"Move",{
    changes={{subject=one,fields={"line"},orders={"line"}}},
})
local life=S.Presence.define("Piece")
C.equal("generated presence",life.fields[1][1],"Piece.present")
