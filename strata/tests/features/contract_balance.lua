-- A quantity backed by an existing private field must retain its visibility
-- and report requested, amended and applied deltas separately at both bounds.
local S=require("lua.standard")
local a=require("lua.author")
local C=require("tests.contracts.check")
local D=require("lua.standard.definition")
local defs=S.Definitions()
local value=defs:field("charge","int",4,{visibility="self"})
local flag=defs:field("locked","bool",false)
local Q=S.Quantity
local function invalid(spec,reason)
    local ok,why=pcall(Q.define,"Invalid",spec)
    C.equal("invalid quantity",ok,false)
    assert(why:find(reason,1,true),why)
end
for _,n in ipairs({-1,1.25,2147483648}) do invalid({maximum=n},"invalid quantity bound") end
invalid({field=flag},"expected integer quantity")
invalid({field=value,visibility="*"},"existing field")
invalid({field=value,initial=1},"existing field")
invalid({field=value,minimum=5},"outside bounds")
local charge=Q.define("Power",{field=value,minimum=2,maximum=6,subject="cell",change="Adjust"})
local raw=Q.define("Raw")
local book=S.compose({entities={{id=1},{id=2}},definitions={
    D.command("Alter","by:int",{},"int",charge.change(a.ref(1),a.arg("by"))),
    D.command("Flip","",{a.set(a.ref(1),flag,true)}),
    D.command("RawAdd","by:int",{},"int",raw.change(a.ref(1),a.arg("by"))),
},rules={D.rule("before","Limit","Adjust",{
    a.when(a.get(a.arg("cell"),flag),{a.amend("amount",-1)}),
})}},defs:library(),charge,raw)
local base=require("lua.strata").open(arg[1],book)
local deltas={-2147483648,-7,-2,-1,0,1,2,7,2147483647}
local function step(s,prior,delta,locked)
    local effective=locked and -1 or delta
    local final=math.min(6,math.max(2,prior+effective))
    local before=s:save()
    C.equal("unamended projection",s:query(1,"Power.project",{1,delta}),math.min(6,math.max(2,prior+delta)))
    C.unchanged("price projection",s,before)
    local since=s:event()
    local applied=assert(s:submit(1,"Alter",{delta}))
    C.equal("applied delta",applied,final-prior)
    C.equal("holder projection",s:project(1,1,"charge"),final)
    C.equal("observer projection",s:project(2,1,"charge"),nil)
    local row=C.only(s,charge.changed,since)
    C.list("quantity evidence",{row.subject,row.before,row.requested,row.effective,row.after,row.applied},
        {1,prior,delta,effective,final,final-prior})
    return final
end
for _,initial in ipairs(deltas) do
    local s=base:fork()
    local prior=step(s,4,initial,false)
    for _,n in ipairs(deltas) do
        local branch=s:fork()
        local nextAmount=step(branch,prior,n,false)
        C.command(branch,1,"Flip",{})
        step(branch,nextAmount,n,true)
        C.recover(branch)
    end
end
local s=base:fork()
C.equal("unbounded high",s:submit(1,"RawAdd",{2147483647}),2147483647)
local before=s:save()
local ok,why=s:submit(1,"RawAdd",{1})
C.equal("overflow refused",ok,nil)
assert(why:find("overflow",1,true),why)
C.unchanged("overflow evidence",s,before)
C.recover(s)
