-- Reject identity changes before reserving slots. After a setup failure
-- the author may restore the original rows and finish the same catalog.
local S=require("lua.standard")
local C=require("tests.contracts.check")
local catalog=S.Creation.catalog
C.rejects("expected Field reference",catalog,{memberOf=false})
for _,key in ipairs({"","id"}) do
    C.rejects("expected a membership field",catalog,{memberOf=key})
end
C.rejects("consecutive IDs",catalog,{memberOf="parent",entities={{id=2}}})
local f=catalog{memberOf="parent"}
for _,key in ipairs({false,""}) do C.rejects("invalid or duplicate model",f.define,f,key,{}, {}) end
for _,row in ipairs({{id=7},{parent=1}}) do
    C.rejects("catalog owns membership identities",f.define,f,"bad",{},{row})
end
C.rejects("catalog owns entity IDs",f.add,f,{id=1})
local id=f:add({n=1})
f:define("A",{}, {})
C.rejects("invalid or duplicate model",f.define,f,"A",{}, {})
local item=f:instance("A",id)
C.rejects("duplicate instance",f.instance,f,"A",id)
item.id=4
C.rejects("invalid or duplicate instance",f.instance,f,"A",id)
C.rejects("consecutive IDs",f.finish,f)
item.id=id
f:finish()
C.rejects("already compiled",f.add,f)
local rows={{id=1}}
local staged=catalog{memberOf="parent",entities=rows}
staged:define("Pair",{},{{n=4},{n=7}})
local original=staged:instance("Pair",1)
rows[1]={id=1}
C.rejects("instance changed during setup",staged.finish,staged)
C.equal("no partial allocation",#rows,1)
rows[1]=original
local finished=staged:finish()
C.equal("one allocation",#finished,4)
C.equal("first member",finished[2].n,4)
C.equal("second member",finished[3].parent,1)
