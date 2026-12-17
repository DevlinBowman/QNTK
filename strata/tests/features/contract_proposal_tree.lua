-- A valid first pick can have no continuation. Compare the public candidate
-- tree, partial proposals and inspection against the underlying ordered inputs.
local S=require("lua.standard")
local T=S.Targets
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local s=require("lua.strata").open(arg[1],{entities={{id=1},{id=2}},definitions={
    D.query("First","","list",a.list(one,two)),
    D.guarded_query("Next","lead:ref","list",a.eq(a.arg("lead"),two),a.list(one),a.empty()),
    D.command("Save","",{a.emit("Bound",a.list(two,one))}),
    D.fact("Bound","items:list"),
}})
local record={route="Join",inputNames={lead=true,other=true},fixed=0,direct=true,inputs={
    {name="lead",kind="ref",query="First"},{name="other",kind="optional_ref",query="Next"},
}}
local purchase={route="Pay",inputNames={item=true},fixed=1,direct=false,
    inputs={{name="item",payment=true,kind="ref",query="First"}}}
local before=s:save()
local prices=T.candidate(s,1,purchase,{},{describe=function(_,id) return {id=id} end})
local priced=prices.expand()
C.equal("payment products",#priced,2)
for i,row in ipairs(priced) do
    C.equal("payment marker",row.data.payment,true)
    C.equal("fixed product",row.args[1],i)
    C.equal("payment input",row.data.input,"item")
end
local tree=T.candidate(s,1,record,{},{describe=function(_,id) return {id=id} end})
C.equal("deferred route",tree.command,"Join.declare.play")
local children=tree.expand()
C.equal("dead end pruned",#children,1)
local child=children[1]
C.equal("viable lead",child.data.id,2)
C.equal("partial probe omitted",child.probe,nil)
local leaf=child.expand()[1]
C.equal("fully bound",leaf.command,"Join.play")
C.list("submission order",leaf.args,{2,1})
for _,bad in ipairs({0,-1,false,"1"}) do
    local bindings={lead=2,other=bad}
    local result=T.check(s,1,record,{},bindings)
    C.equal("invalid optional",result.reason,"invalid input")
    C.equal("invalid name",result.parameter,"other")
    local name,items=T.choices(s,1,record,{},bindings)
    C.equal("invalid selector",name,nil)
    C.list("invalid options",items,{})
end
local name,items=T.choices(s,1,record,{},{lead=2,other=1})
C.equal("all supplied",name,nil)
C.list("no further choices",items,{})
C.unchanged("tree is read only",s,before)
C.command(s,1,"Save",{})
local event=s:events("Bound")[1]
local row=s:entry(s:position(event))
C.list("nameless targets",T.inspect(s,{targets=1},row,function(id,label)
    C.equal("no slot label",label,nil)
    return id
end),{2,1})
local only={occurrences={{name="job",slot=1,index=1}}}
local function inspect(value) return T.inspect(s,only,{args={value}}) end
C.equal("no occurrence",#inspect(0),0)
C.equal("standalone occurrence",inspect(event)[1].occurrence,event)
