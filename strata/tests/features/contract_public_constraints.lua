-- A route offered without checking legality must suppress mapped denials.
-- Metadata can only advertise constraints supported by its public signature.
local C=require("tests.contracts.check")
local a=require("lua.author")
local inputs=require("lua.viewer_input")
local semantics=require("lua.standard.authoring.vocabulary.requirements")
local policy={Play={Test={hidden="refused"}}}
local decision={operation="Test",reason="hidden",status="blocked"}
local candidate={command="Play"}
C.equal("public reason",inputs.reason(policy,candidate,decision),"refused")
local _,offered=inputs.advertise({disclosure="legal"},candidate,true)
candidate.offered=offered
C.equal("private reason",inputs.reason(policy,candidate,decision),nil)
for _,offer in ipairs({42,false,{},{query="Q",command="Play"}}) do
    C.rejects("expected a public offer query",inputs.advertise,
        {disclosure="legal"},{command="Play",offer=offer})
end
local rows={{name="Play",params="piece:ref count:int"}}
local def={name="Play",exported=true,requirements={
    {parameter="absent",minimum=5},
    {parameter="piece",relation="Unit",origin="piece"},
    {parameter="piece",concept="UnknownKind"},
    {parameter="piece",concept="Unit"},
},body={
    a.guard(true,"opaque"),a.guard(a.lt(0,a.arg("count")),"positive"),
}}
semantics.describe({definitions={def,{name="Unit",category="concept",exported=true},
    {name="UnknownKind",category="other",exported=true}}},rows)
local piece,count=unpack(rows[1].inputs)
C.list("genuine category",piece.concepts,{"Unit"})
C.list("unconfirmed relation",piece.relations,{})
C.equal("recognized guard",count.minimum,1)
for _,source in ipairs({{},{body={false,a.guard(a.lt(0,a.arg("count")),"late")}}}) do
    source.name,source.exported="Play",true
    semantics.describe({definitions={source}},rows)
    C.equal("no unconditional bound",rows[1].inputs[2].minimum,nil)
end
