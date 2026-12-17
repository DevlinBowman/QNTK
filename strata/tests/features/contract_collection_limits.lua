-- Exercise rejection sampling at half the 32-bit domain, invalid operands
-- on either side of a merge, and the retained-list size boundary.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local args="low:int high:int"
local roll=a.sample(a.arg("low"),a.arg("high"))
local function merge(left,right)
    return a.discard(a.merge_ids(left,right))
end
local ascending,descending=a.list(one,two),a.list(two,one)
local s=require("lua.strata").open(arg[1],{seed=1000,entities={{id=1},{id=2}},definitions={
    D.command("Roll",args,{},"int",roll),
    D.command("Abort",args,{a.discard(roll),a.guard(false,"late")}),
    D.command("Left","",{merge(descending,ascending)}),
    D.command("Right","",{merge(ascending,descending)}),
    D.command("Repeat","",{merge(a.empty(),a.list(two,two))}),
    D.command("At","n:int",{},"ref",a.nth(ascending,a.arg("n"))),
    D.command("Negative","",{},"int",a.sub(-2147483648,1)),
    D.query("Check","who:id","bool",a.exists(a.arg("who"))),
    D.query("Size","items:list","int",a.count(a.arg("items"))),
    D.command("Publish","",{
        a.emit("Bound",a.no_ref()),a.emit("Bound",a.some_ref(two)),a.retire(two),
    }),
    D.fact("Bound","unit:optional_ref"),
    D.query("Identity","","id",a.id(one)),
}})
for _,name in ipairs({"Left","Right","Repeat"}) do
    C.fault(s,1,name,{},"expected strictly increasing identities")
end
for _,i in ipairs({-1,0,3}) do C.fault(s,1,"At",{i},"invalid list index") end
C.fault(s,1,"Negative",{},"integer overflow")
local function fails(name,value,reason)
    local ok,why=pcall(s.query,s,1,name,{value})
    assert(not ok and why:find(reason,1,true),tostring(why))
end
for _,n in ipairs({-1,2147483647}) do
    fails("Size",n,"invalid list")
    fails("Check",n,"unknown identity")
end
C.equal("identity display",s:projection_kind("Identity",true),"entity")
local wide={-2147483648,0}
C.command(s,1,"Abort",wide,"late")
-- Seed 1000 produces 2678429223 first. The first accepted value is
-- the next word below 2147483649. Check the following draw too.
local value=1000
local function nextWord()
    value=(value*1664525+1013904223)%4294967296
    return value
end
local rejected=0
while nextWord()>2147483648 do rejected=rejected+1 end
assert(rejected>0)
C.equal("uniform tail rejection",assert(s:submit(1,"Roll",wide)),value-2147483648)
s=C.recover(s)
C.equal("full interval",assert(s:submit(1,"Roll",{-2147483648,2147483647})),nextWord()-2147483648)
C.command(s,1,"Publish",{})
s=C.recover(s)
local all=s:events("Bound")
C.list("absent optional",s:events("Bound",nil,nil,"unit",0),{all[1]})
C.list("retired optional",s:events("Bound",nil,nil,"unit",2),{all[2]})
