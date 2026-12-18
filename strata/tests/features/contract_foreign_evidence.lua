-- Well-typed receipts can still link to the wrong opening. Exercise both
-- inspectors with a foreign link and the same event kinds under a valid one.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local payments=require("lua.standard.payment.settlement.receipts")
local one=a.ref(1)
local zero=a.opening()
local id=a.id(one)
local settle=S.Settlement.define("Check",{
    scope=one,consequence={when=function() return false end,
        treatments={{name="Clear",where=function() return true end,apply=function() return {} end}}},
})
local function build(foreign)
    local receipt=a.var("receipt")
    local owner=foreign and a.var("prior") or receipt
    local book=S.compose({entities={{id=1}},definitions={
        D.command("Post","",{
            a.let("prior",a.publish("Payment.opened",id,id,a.anchor())),
            a.let("receipt",a.publish("Payment.opened",id,id,a.anchor())),
            a.let("line",a.publish("Payment.Coins.paid",owner,id,id,2,zero,zero)),
            a.emit("Payment.committed",receipt,id,id,a.var("line"),1,zero),
            a.let("step",a.publish("Check.treated",owner,1,1,a.list(one),zero)),
            a.emit("Check.settled",receipt,1,a.var("step"),zero),
            a.emit("Check.joined",receipt,1,a.var("line"),zero),
        },"event",receipt),
    }},settle,payments.library({"Coins"}))
    local s=require("lua.strata").open(arg[1],book)
    local key=assert(s:submit(1,"Post",{}))
    return C.recover(s),key,s:events("Check.settled")[1]
end
local s,key,event=build(true)
local before=s:save()
C.rejects("broken payment link",S.Payment.inspect,s,1,key)
C.rejects("broken treatment link",S.Settlement.inspect,s,"Check",event)
C.rejects("broken treatment link",S.Settlement.inspect,s,"Check",s:events("Check.joined")[1])
C.unchanged("bad evidence",s,before)
s,key,event=build(false)
C.equal("same payment",S.Payment.inspect(s,1,key).lines[1].amount,2)
C.list("same settlement",S.Settlement.inspect(s,"Check",event).waves[1][1].subjects,{1})
