-- An extension must update the executable and its inspection graph together.
-- Reusing the source book must not copy a sibling's grants or generated users.
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local permission=S.define("Permission","Permit")
local test=S.define("Query","Eligible")
local graph=S.catalog()
local empty=graph:compile{entities={{id=1}},definitions={}}
local added=D.compose(empty,{definitions={D.query(test,"item:ref","bool",true)}})
assert(Session.open(arg[1],added):record("SymbolProgram",test.name).id==test.id)
assert(empty.records.SymbolProgram[test.name]==nil)
local base=graph:compile(D.compose({entities={{id=1}},definitions={
    D.query(test,"item:ref","bool",a.eq(a.arg("item"),a.ref(1))),
}},R.permission(permission,"item:ref")))
local function grant(name)
    return R.extend(base,permission,{[name]={priority=1,where=test(a.arg("item"))}})
end
local left,right=grant("Left"),grant("Right")
local function check(s,name,absent)
    local program="Permit.grant."..name
    assert(s:record("SymbolProgram",program).id==permission.id)
    C.rejects("unknown record",s.record,s,"SymbolProgram","Permit.grant."..absent)
    local users=S.usedBy(s,test)
    assert(#users==1 and users[1].id==permission.id)
    assert(s:query(1,program,{1})==1)
end
local first=Session.open(arg[1],left)
check(first,"Left","Right")
check(C.recover(first),"Left","Right")
check(Session.open(arg[1],right),"Right","Left")
assert(#S.usedBy(Session.open(arg[1],base),test)==0)

-- Ordinary fragment composition and policy transforms use the same indexer.
local send=S.define("Action","Send",{present={"item"}})
local action=R.action(send,{params="item:ref",requires={{"present",true}},apply={}})
local combined=D.compose(base,action)
local moved=R.redirect(combined,send,"item",{Change={priority=1,where=test(a.arg("item")),value=a.ref(1)}})
local s=Session.open(arg[1],moved)
local readers={}
for _,row in ipairs(S.usedBy(s,test)) do readers[row.id]=true end
assert(readers["Rule.Send.redirect.item"] and readers["Rule.Send.redirect.item.preview"])
assert(s:record("SymbolProgram","Send").id==send.id)
assert(#S.usedBy(Session.open(arg[1],combined),test)==0)

local published=R.publish(combined,{present=test})
local publishedSession=Session.open(arg[1],published)
local references=S.usedBy(publishedSession,test)
assert(#references==1 and references[1].id==send.id)
assert(#S.usedBy(Session.open(arg[1],combined),test)==0)
