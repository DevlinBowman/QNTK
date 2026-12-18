-- A quote has setup policy, executable price inputs and a computed result.
-- The parent installs the contributions and passes the result to a second operation.
local S = require("lua.standard")
local P = S.Parameter
local D = require("lua.standard.definition")
local a = require("lua.author")
local engine = require("lua.strata")
local check = require("tests.contracts.check")
check.rejects("setup parameter",P.inputs,{size=P.role("setup",P.integer(1,3))})
local actor = a.actor()
local credit = a.get(actor,"credit")
local Award = S.Symbols.define("Operation","Award")
local Quote = S.Action "Quote" {
    limit=P.role("setup",P.integer(0,9)),
    fee=P.role("cost",P.integer(0,9)),
    extra=P.optional(P.role("cost",P.integer(0,3))),
    contract={
        requires={withinLimit=function(use) return use.fee+(use.extra or 0)<=use.limit end},
        outputs={affordable="requirement",pay="contribution",paid="result",limit="setup"},
    },
    build=function(use,_,get)
        local price = get("fee")
        if use.extra then price=a.add(price,get("extra")) end
        return {limit=use.limit,affordable=a.guard(a.negate(a.lt(credit,price)),"poor"),
            pay=a.set(actor,"credit",a.sub(credit,price)),paid=price}
    end,
}
local Purchase = Quote:define "Purchase" {}
local Shop = S.Concept "Shop" {steps=P.many(Quote.check)}
local info = Purchase:describe()
assert(info.inputs.limit.role=="setup" and info.inputs.extra.optional and info.inputs.fee.role=="cost")
assert(info.outputs.paid=="result" and info.requires[1]=="withinLimit")
info.outputs.pay = nil
assert(Purchase:describe().outputs.pay=="contribution")
check.rejects("withinLimit",Purchase,{limit=4,fee=4,extra=1})

local function open(extra)
    local shop = Shop "Market" {steps={Purchase{fee=3,extra=extra,limit=6}}}
    local graph = S.Symbols.catalog()
    local parts = Quote:compose(shop,"steps",nil,graph:scope(shop),function(part)
        assert(part.limit==6)
        return {part.affordable,part.pay,a.invoke(Award,part.paid)}
    end)
    local command = D.command("Buy","",parts[1])
    command.declaration = shop
    return engine.open(arg[1],graph:compile{
        fields={{"credit","int",5}},entities={{id=1}},
        definitions={command,D.fact("Bonus","n:int"),D.procedure(Award,"paid:int",{
            a.when(a.lt(3,a.arg("paid")),{a.emit("Bonus",a.arg("paid"))}),
        })},
    })
end
for _,extra in ipairs({false,0,2,3}) do
    local session=open(extra or nil)
    local before=session:save()
    local ok=session:submit(1,"Buy",{})
    if extra==3 then
        assert(not ok and session:save()==before)
    else
        assert(ok)
        for _,s in ipairs({session,session:replay(),session:restore(session:save())}) do
            local owner=S.Symbols.describe(s,"Concept.Market")
            local app=owner.applications["steps.1"]
            assert(owner.contract.steps[1].limit==6)
            assert(app.values.limit==nil and #app.reads.fee==3)
            assert((app.reads.extra~=nil)==(extra~=false))
            assert(S.Symbols.describe(s,app.definition).contract.interface.outputs.paid=="result")
            assert(s:get(1,"credit")==2-(extra or 0))
            assert(#s:events("Bonus")==(extra==2 and 1 or 0))
            if extra==2 then assert(s:latest("Bonus").inputs.n==5) end
        end
    end
end

local function invalid(output,reason)
    local Broken = S.Action "Broken" {
        contract={outputs={gate="requirement",label="setup"}},
        build=function() return output end,
    }
    local Test = S.Concept "Test" {steps=P.many(Broken.check)}
    local owner = Test "Invalid" {steps={Broken{}}}
    check.rejects(reason,Broken.compose,Broken,owner,"steps")
end
invalid({gate=a.guard(true,"ok")},"missing output label")
invalid({gate=a.guard(true,"ok"),label={a.emit("Bonus",1)}},"setup scalar")
invalid({gate=a.set(actor,"credit",1),label=1},"expected a guard")
invalid({gate=a.guard(true,"ok"),label=0,other=1},"undeclared output other")
