-- One player-supplied X prices a single adjusted resource and remains
-- the original quantity when queued work finally resolves.
local Q = require("qntk")
local S = require("lua.standard")
local D = require("lua.standard.definition")
local a = require("lua.author")
local T,P = S.Timing,S.Payment
local one = a.ref(1)
local choice = Q.Parameter.inputs {x=Q.Parameter.integer(0,5)}
local x = choice.byName.x
local profile = T.define {activation=T.Requested,execution=T.Queued,interruption=T.Open,allowance={true}}
local term = P.Resource {
    subject=one,operation="Spend",balance=a.get(one,"fuel"),amount=a.add(3,x),
    adjust=function(base) return a.sub(base,1) end,
}
local declare = S.Declaration.define("Play",{
    params=choice.params,requires=choice.requires,timing="Open",profiles={Open=profile},source=one,
    payment=P.All {payer=one,source=one,terms={term}},
    work={controller=one,proc="Apply",args=choice.values},
})
local game = S.compose({
    fields={{"fuel","int",6},{"received","int",-1}},entities={{id=1}},
    definitions={
        D.procedure("Spend","who:ref n:int",{a.set(one,"fuel",a.sub(a.get(one,"fuel"),a.arg("n")))}),
        D.procedure("Apply",choice.params,{a.set(one,"received",x)}),
        D.command("Run","",{a.resolve()}),
    },
},P.library({"Spend"}),S.Declaration.library(),declare)

local s = Q.strata.open(arg[1],game)
for _,n in ipairs({-1,0,2,4,5,6}) do
    local f = s:fork()
    local allowed = f:query(1,"Play.allowed",{x=n})
    local ok,why = f:submit(1,"Play.play",{x=n})
    assert((allowed==1)==(n>=0 and n<=4) and (not not ok)==(allowed==1))
    if ok then
        local bill = P.inspect(f,1,f:events("Payment.opened")[1])
        assert(#bill.lines==1 and bill.lines[1].amount==n+2 and bill.adjustments[1].base==n+3)
        f = f:restore(f:save())
        assert(f:get(1,"received")==-1 and f:submit(1,"Run",{}))
        assert(f:get(1,"received")==n and f:get(1,"fuel")==4-n and f:replay():save()==f:save())
    else
        assert(f:save()==s:save() and why==(n==5 and "cannot pay Spend" or "x outside declared range"))
    end
end
print("Bounded declaration inputs, adjusted debit and queued argument recovery passed")
