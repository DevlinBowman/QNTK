-- Two agents may bill one sponsor or separate sponsors. Compare the quoted
-- limit with aggregate spending and preserve each agent's identity in receipts.
local a=require("lua.author")
local P=require("lua.standard").Payment
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("tests.contracts.check")
local function wallet(agent) return a.get(agent,"sponsor") end
local function funds(account) return a.get(account,"credits") end
local function spend(name)
    local account=wallet(a.arg("agent"))
    return D.procedure(name,"agent:ref n:int",{a.set(account,"credits",a.sub(funds(account),a.arg("n")))})
end
local params="x:int y:int ceiling:int"
local function term(computed,id,op,n)
    local agent=a.ref(id)
    local account=wallet(agent)
    local spec={operation=op,subject=agent,amount=n,balance=funds(account)}
    if computed then
        spec.account,spec.pool=account,"sponsors"
        spec.balance=a.min(spec.balance,id==1 and a.arg("ceiling") or 5)
    end
    return P.Resource(spec)
end
local function invoice(name,computed)
    local x,y=a.arg("x"),a.arg("y")
    local plan=P.All{payer=a.ref(1),source=a.ref(2),terms={
        term(computed,1,"Price",x),term(computed,2,"Tax",y),
    }}
    plan.params=params
    return D.compose(R.action(name,plan),{definitions={
        D.command(name.."Pay",params,{a.invoke(name,x,y,a.arg("ceiling"))}),
    }})
end
local book=D.compose({
    fields={{"sponsor","ref",3},{"credits","int",5}},
    entities={{id=1},{id=2},{id=3},{id=4}},
    definitions={spend("Price"),spend("Tax"),D.command("Split","",{a.set(a.ref(2),"sponsor",a.ref(4))})},
},P.library({"Price","Tax"}),invoice("Field",false),invoice("Computed",true))

local function verify(s,split,x,y)
    C.equal("first sponsor",s:get(3,"credits"),5-x-(split and 0 or y))
    C.equal("second sponsor",s:get(4,"credits"),5-(split and y or 0))
    local _,id=C.only(s,"Payment.opened")
    local bill=P.inspect(s,1,id)
    C.equal("payer",bill.payer,1)
    C.equal("source",bill.source,2)
    C.equal("line count",#bill.lines,2)
    for i,line in ipairs(bill.lines) do
        C.equal("supplier",line.supplier,i)
        C.equal("operation",line.operation,i==1 and "Price" or "Tax")
        C.equal("charge",line.amount,i==1 and x or y)
    end
    C.recover(s)
end

local function check(base,split,name,x,y,limit)
    local s=base:fork()
    local args={x,y,limit}
    local reason
    if x>limit then reason="cannot pay Price"
    elseif y>5 then reason="cannot pay Tax"
    elseif not split and x+y>limit then reason="insufficient combined balance" end
    local before=s:save()
    C.equal(name:lower().." capacity",s:query(1,name..".allowed",args),reason and 0 or 1,args)
    C.unchanged("admission",s,before)
    C.command(s,1,name.."Pay",args,reason)
    if not reason then verify(s,split,x,y) end
end
for _,split in ipairs({false,true}) do
    local s=require("lua.strata").open(arg[1],book)
    if split then assert(s:submit(1,"Split",{})) end
    for x=1,6 do for y=1,6 do
        check(s,split,"Field",x,y,5)
        for limit=2,5 do check(s,split,"Computed",x,y,limit) end
    end end
end
