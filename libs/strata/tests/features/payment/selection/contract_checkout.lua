-- Follow every viable answer for an overlapping, sampled payment. A refusal
-- on the fourth delivery must recover the last private prompt without spending.
local a=require("lua.author")
local S=require("lua.standard")
local P=S.Payment
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("tests.contracts.check")
local assignments=require("tests.contracts.assignments")
local payer,partner=a.ref(1),a.ref(2)
local fund,paid=a.get(payer,"fund"),a.get(payer,"paid")
local items=a.arg("sample")
local draw=S.Selection.define("Draw",{mode="sample",items=a.lookup("stock",true),count=5})
local deliver=S.Distribution.define("Split",{
    params="blocked:ref",items=paid,recipients=a.list(payer,partner),perRecipient=2,
    apply=function(recipient,item,index)
        local refuse=a.both(a.eq(index,4),a.eq(item,a.arg("blocked")))
        return {a.set(item,"recipient",recipient),a.guard(a.negate(refuse),"final refusal")}
    end,
})
local function fee(n)
    return P.Resource{operation="Spend",subject=payer,amount=n,balance=fund}
end
local plan=P.All{payer=payer,source=partner,terms={
    fee(1),
    P.Selection{operation="Collect",subject=payer,amount=2,candidates=items},
    fee(2),
    P.Selection{operation="Collect",subject=payer,amount=2,candidates=a.take(items,3),selected=a.nth(items,2)},
}}
plan.params="sample:list"
local entities={{id=1},{id=2}}
for i=3,8 do entities[i]={id=i,stock=true} end
local book=S.compose({
    fields={{"stock","bool",false},{"paid","list",0},{"fund","int",3},{"recipient","ref",1}},
    entities=entities,seed=93,
    definitions={
        D.procedure("Spend","who:ref amount:int",{a.set(payer,"fund",a.sub(fund,a.arg("amount")))}),
        D.procedure("Collect","who:ref item:ref",{a.set(payer,"paid",a.append(paid,a.arg("item")))}),
        D.command("Order","",{
            a.let("drawn",draw.select()),a.invoke("Invoice",a.var("drawn")),
            deliver.distribute(a.nth(a.var("drawn"),1)),
        }),
    },
},draw,deliver,P.library({"Spend","Collect"}),R.action("Invoice",plan))

local function verify(s,sample,path)
    local ids={path[1],path[2],sample[2],path[3]}
    C.equal("finished",s:pending(1),nil)
    C.equal("balance",s:get(1,"fund"),0)
    C.list("actual payments",s:items(s:get(1,"paid")),ids)
    local _,id=C.only(s,"Payment.opened")
    local lines=P.inspect(s,1,id).lines
    C.equal("receipt size",#lines,6)
    C.equal("first fee",lines[1].amount,1)
    C.equal("second fee",lines[4].amount,2)
    local completion=C.only(s,deliver.completed)
    C.list("distributed payments",s:items(completion.items),ids)
    for i,index in ipairs({2,3,5,6}) do
        C.equal("paid subject",lines[index].subject,ids[i])
        C.equal("delivery",s:get(ids[i],"recipient"),(i-1)%2+1)
    end
    C.recover(s)
end

local function waiting(s,sample,node)
    local selected=C.only(s,draw.selected)
    C.list("frozen sample",s:items(selected.selected),sample)
    C.equal("payment unopened",#s:events("Payment.opened"),0)
    C.equal("unspent",s:get(1,"fund"),3)
    C.equal("chooser privacy",s:pending(2),nil)
    local offer=assert(s:pending(1))
    C.list("viable choices",offer.choices,node.choices)
    local before=s:save()
    C.equal("other actor",s:answer(2,offer,node.choices[1])~=nil,false)
    C.unchanged("wrong actor",s,before)
    C.equal("reserved unavailable",s:answer(1,offer,sample[2])~=nil,false)
    C.unchanged("invalid answer",s,before)
    return before
end

local function advance(node,path,id)
    path[#path+1]=id
    node=node.branches[id]
    while #node.choices==1 do
        path[#path+1]=node.choices[1]
        node=node.branches[node.choices[1]]
    end
    return node
end

local passed,refused=0,0
local function explore(s,sample,node,path)
    local before=waiting(s,sample,node)
    for _,id in ipairs(node.choices) do
        local branch=C.recover(s:fork())
        local choices={unpack(path)}
        local rest=advance(node,choices,id)
        local ok,reason=branch:answer(1,branch:pending(1),id)
        if #rest.choices>0 then
            assert(ok,reason)
            explore(branch,sample,rest,choices)
        elseif choices[3]==sample[1] then
            C.equal("final refusal",ok~=nil,false)
            C.equal("late cause",reason,"final refusal")
            C.unchanged("restore prompt",branch,before)
            waiting(C.recover(branch),sample,node)
            refused=refused+1
        else
            assert(ok,reason)
            verify(branch,sample,choices)
            passed=passed+1
        end
        C.unchanged("branch isolation",s,before)
    end
end

local s=require("lua.strata").open(arg[1],book)
assert(s:submit(1,"Order",{}))
local sample=s:items(C.only(s,draw.selected).selected)
local tree=assignments({sample[2]},{items=sample,count=2},{items={unpack(sample,1,3)},count=1})
explore(s,sample,tree,{})
C.equal("successful leaves",passed,6)
C.equal("refused leaves",refused,6)
