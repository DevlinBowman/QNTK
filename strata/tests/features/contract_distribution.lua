-- Vary headcount, quota and roster order independently. Audit both policies
-- against the sampled order and exercise refusals at the final assignment.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local entities={{id=1},{id=2},{id=3}}
for id=4,14 do entities[id]={id=id,available=true} end
local supply=a.lookup("available",true)
local sample=S.Selection.define("Draw",{items=supply,mode="sample",count=10})
local params="first:ref second:ref third:ref size:int quota:int blocked:int refuse:int"
local roster=a.take(a.list(a.arg("first"),a.arg("second"),a.arg("third")),a.arg("size"))
local quota,blocked,refuse=a.arg("quota"),a.arg("blocked"),a.arg("refuse")
local function dispatch(name,policy)
    local deal=S.Distribution.define(name,{
        params="items:list roster:list quota:int blocked:int refuse:int",
        items=a.arg("items"),recipients=a.arg("roster"),perRecipient=quota,order=policy,
        canAssign=function(_,_,index) return a.negate(a.eq(index,blocked)) end,
        apply=function(owner,item,index)
            return {
                a.set(item,"owner",owner),a.set(item,"available",false),
                a.guard(a.negate(a.eq(index,refuse)),"delivery refused"),
            }
        end,
    })
    return D.compose(deal,{definitions={
        D.query(name.."Ready",params,"bool",deal.allowed(a.take(supply,10),roster,quota,blocked,refuse)),
        D.command(name.."Run",params,{deal.distribute(sample.select(),roster,quota,blocked,refuse)}),
    }})
end

local game=S.compose({
    definitions={D.query("Supply","","list",sample.candidates())},
    seed=17,entities=entities,fields={{"available","bool",false},{"owner","ref",1}},
},sample,dispatch("Rotate","roundRobin"),dispatch("Pack","blocks"))
local base=require("lua.strata").open(arg[1],game)

local function inspect(s,name,people,n)
    local selected=C.only(s,sample.selected)
    local items=s:items(selected.selected)
    C.equal("sample size",#items,10)
    local receipt=C.only(s,name..".completed")
    local _,finish=C.only(s,name)
    local origin=s:context(finish).action
    C.equal("completion action",receipt.distribution,origin)
    C.list("completion roster",s:items(receipt.recipients),people)
    C.equal("quota",receipt.perRecipient,n)
    local rows=s:events(name..".assigned")
    C.equal("deliveries",#rows,#people*n)
    local used,owners={},{}
    for i,event in ipairs(rows) do
        local row=s:inputsAt(event)
        local seat=name=="Rotate" and (i-1)%#people+1 or math.ceil(i/n)
        C.equal("assignment action",row.distribution,origin)
        C.equal("ordinal",row.index,i)
        C.equal("sample order",row.item,items[i])
        C.equal("recipient",row.recipient,people[seat])
        used[i],owners[items[i]]=items[i],people[seat]
    end
    C.list("used prefix",s:items(receipt.items),used)
    local seen={}
    for _,id in ipairs(items) do
        C.equal("sample identity",id>=4 and id<=14 and not seen[id],true)
        seen[id]=true
    end
    local left={}
    for id=4,14 do
        if not owners[id] then left[#left+1]=id end
        C.equal("delivery effect",s:get(id,"owner"),owners[id] or 1)
        C.equal("remaining supply",s:get(id,"available"),owners[id] and 0 or 1)
    end
    C.list("residual pool",s:query_items(1,"Supply",{}),left)
end

local function check(name,order,size,n)
    local s=base:fork()
    local args={order[1],order[2],order[3],size,n,0,0}
    local saved=s:save()
    if n>0 then
        args[6]=size*n
        C.equal("assignment preview",s:query(1,name.."Ready",args),0,args)
        C.command(s,1,name.."Run",args,name..".check.assignment")
        args[6],args[7]=0,size*n
        C.equal("live refusal",s:query(1,name.."Ready",args),1,args)
        C.command(s,1,name.."Run",args,"delivery refused")
        args[7]=0
    end
    C.equal("assignment preview",s:query(1,name.."Ready",args),1,args)
    C.unchanged("preflight isolation",s,saved)
    C.command(s,1,name.."Run",args)
    local clean=base:fork()
    assert(clean:submit(1,name.."Run",args))
    C.unchanged("same sample after refusal",s,clean:save())
    inspect(C.recover(s),name,{unpack(order,1,size)},n)
end
for first=1,3 do for second=1,3 do
    if first~=second then
        local order={first,second,6-first-second}
        for _,name in ipairs({"Rotate","Pack"}) do
            for size=2,3 do for n=0,3 do check(name,order,size,n) end end
        end
    end
end end
