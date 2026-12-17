-- Two indistinguishable fees move to one sponsor. Track each unit back to
-- its grant and distinguish the obligations even when all totals agree.
local a=require("lua.author")
local S=require("lua.standard")
local P=S.Payment
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local actor,key=a.actor(),a.arg("key")
C.rejects("allocation owns debit",P.Obligation,"Invalid",{
    allocation=S.Allocation("Credit",3,{}),debit=function() error("unexpected debit") end,
})
local function open(order)
    local credit=S.Allocation("Units",3,{order=order})
    local fee=P.Obligation("Fee",{allocation=credit,default=3,
        accept=function(id) return a.get(id,"present") end})
    local game=D.compose({
        entities={{id=1},{id=2},{id=3}},fields={{"present","bool",true}},
        definitions={
            D.fact("Gift",""),
            D.command("Grant","n:int",{
                a.discard(a.invoke("Units.credit",actor,a.arg("n"),a.publish("Gift"))),
            }),
            D.command("Spend","n:int",{},"event",a.invoke("Units.debit",actor,a.arg("n"))),
            D.command("Open","",{},"event",a.invoke("Fee.open",actor,4,1)),
            D.command("Move","key:event",{a.invoke("Fee.transfer",key,a.ref(3))}),
            D.command("Leave","",{a.set(actor,"present",false)}),
            D.command("Abort","key:event",{
                a.discard(a.invoke("Fee.settle",key)),a.guard(false,"late refusal"),
            }),
            D.command("Close","key:event",{},"bool",a.invoke("Fee.settle",key)),
        },
    },credit,fee)
    return require("lua.strata").open(arg[1],game)
end

local function balance(s,id,total,held)
    C.equal("ledger total",s:query(1,"Units.balance",{id}),total)
    C.equal("held",s:query(1,"Units.reserved",{id}),held)
    C.equal("spendable",s:query(1,"Units.available",{id}),total-held)
end

local function spent(s,since,receipt,who,obligation,units)
    local seen={}
    for _,event in ipairs(s:events("Units.spent",since)) do
        local row=s:inputsAt(event)
        C.equal("spending obligation",row.obligation,obligation)
        C.equal("debit identity",row.receipt,receipt)
        C.equal("charged account",row.account,who)
        for i=1,row.amount do seen[#seen+1]=row.source end
    end
    C.list("grant attribution",seen,units)
end

local function grant(s,id,n)
    local since=s:event()
    assert(s:submit(id,"Grant",{n}))
    local _,gift=C.only(s,"Gift",since)
    return gift
end

local function prepare(order)
    local s=open(order)
    local keys={}
    for id=1,2 do
        local gift=grant(s,id,4)
        local since=s:event()
        keys[id]=assert(s:submit(id,"Open",{}))
        local bill=P.inspectObligation(s,1,"Fee",keys[id])
        spent(s,since,bill.debit,id,keys[id],{gift})
        balance(s,id,3,3)
    end
    local x=grant(s,3,2)
    local y=grant(s,3,5)
    local units=order=="oldest" and {x,x,y,y,y,y,y} or {y,y,y,y,y,x,x}
    for id,key in ipairs(keys) do
        assert(s:submit(id,"Move",{key}))
        balance(s,id,3,0)
        balance(s,3,7,id*3)
    end
    C.command(s,3,"Spend",{2},"insufficient funds")
    local since=s:event()
    local debit=assert(s:submit(3,"Spend",{1}))
    spent(s,since,debit,3,0,{units[1]})
    balance(s,3,6,6)
    return C.recover(s),keys,units
end

local function close(s,id,key,units,release)
    if release then assert(s:submit(3,"Leave",{})) end
    C.command(s,1,"Abort",{key},"late refusal")
    local since=s:event()
    C.equal("settlement",s:submit(1,"Close",{key}),release and 0 or 1)
    local result=P.inspectObligation(s,1,"Fee",key)
    C.equal("original agent",result.payer,id)
    C.equal("current sponsor",result.obligor,3)
    C.equal("completion",result.status,release and "released" or "settled")
    C.equal("total charge",result.charged,release and 0 or 4)
    if release then
        C.equal("no charge",#s:events("Units.spent",since),0)
        local undo=C.only(s,"Units.reversed",since)
        C.equal("compensated debit",undo.receipt,result.debit)
    else
        spent(s,since,result.finalDebit,3,key,units)
    end
    balance(s,id,release and 4 or 3,0)
    C.command(s,1,"Close",{key},"inactive obligation")
end

for _,order in ipairs({"oldest","newest"}) do
    local base,keys,units=prepare(order)
    for first=1,2 do
        local s=base:fork()
        local other=3-first
        close(s,first,keys[first],{unpack(units,2,4)},false)
        balance(s,3,3,3)
        C.equal("other fee live",P.inspectObligation(s,1,"Fee",keys[other]).status,"active")
        for _,release in ipairs({false,true}) do
            local branch=C.recover(s:fork())
            close(branch,other,keys[other],{unpack(units,5,7)},release)
            balance(branch,first,3,0)
            balance(branch,3,release and 3 or 0,0)
            C.recover(branch)
        end
    end
end
