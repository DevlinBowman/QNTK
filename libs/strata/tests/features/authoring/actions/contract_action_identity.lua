-- A helper can describe an Action without being authorized to perform it.
-- Bind a public expansion, its receipts and redirects to the same declaration.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local S=require("lua.standard.symbols")
local E=require("lua.strata")
local check=require("tests.contracts.check")
local credit=S.define("Action","Credit")
local amount=a.arg("amount")

local function bank(owner)
    local action=R.action(owner,{
        params="amount:int",requires={{"limit",a.lt(amount,4)}},
        apply={a.emit("Gain",amount)},
    })
    return D.compose({entities={{id=1}},definitions={
        D.context(D.fact("Gain","amount:int"),{amount={role="quantity"}}),
    }},action)
end

local book=bank(credit)
local api=C.interface(book)
local function measure(call) return a.discard(C.measure(call,"Gain")) end
local function capture(call) return C.capture("sent",call):run() end
local function install(game,step)
    return C.install(game,D.ability("Transfer","",{step}))
end

-- This used to publish Gain. The helper's shared owner silently replaced
-- the requested program before the adapter checked its kind or visibility.
for _,read in ipairs({api["Credit.allowed"]{amount=2},
        a.invoke("Credit.allowed",2),a.invoke("Credit.check.limit",2)}) do
    for _,wrap in ipairs({measure,capture}) do
        check.rejects("expected a public action",install,book,wrap(read))
    end
end

local update=api.Credit{amount=5}
local decision=api["Credit.allowed"]{amount=5}
local scope=S.catalog():scope(S.define("Action","Bundle"))
local scoped=scope:lower(update,"effect")
local fragment={definitions={D.command("Bundle","",{scoped})}}
local partial=S.catalog()
partial:programs(fragment)
check.equal("deferred owner",partial.ids[credit.id],credit)
assert(E.open(arg[1],D.compose(book,fragment)))
local redirect={Clamp={priority=1,where=a.lt(3,amount),value=3}}
local function reject(game)
    for _,step in ipairs({update,scoped,a.discard(decision)}) do
        local other=install(game,step)
        check.rejects("foreign declaration",E.open,arg[1],other)
        check.rejects("foreign declaration",function() S.catalog():compile(other) end)
    end
    check.rejects("foreign declaration",install,game,measure(update))
    check.rejects("foreign declaration",install,game,capture(update))
    check.rejects("foreign declaration",install,game,capture(scoped))
    check.rejects("foreign declaration",R.redirect,game,credit,"amount",redirect)
end
reject(bank(S.define("Action","Credit")))
reject(bank("Credit"))

-- The interface, its typed decision, a named command and a captured
-- action must see the same amended value, with just one actual credit.
local function run(game)
    local proposal=C.capture("payment",scoped)
    local rules=C.install(game,D.ability("Transfer","",{
        a.discard(decision),proposal:run(),
    }))
    local whole=D.compose(rules,{definitions={D.command("Pay","",{a.invoke("Transfer")})}})
    local s=E.open(arg[1],S.catalog():compile(whole))
    local before=s:save()
    check.equal("effective admission",s:query(1,"Credit.allowed",{5}),1)
    check.unchanged("read alone",s,before)
    check.command(s,1,"Pay",{})
    local row,event=check.only(s,"Gain")
    check.equal("effective receipt",row.amount,3)
    check.equal("owning action",S.explain(s,event).calls[2].symbol,credit.id)
    check.equal("restored receipt",check.only(check.recover(s),"Gain").amount,3)
end
-- A fragment can read one declaration and publish another. Check each
-- substitution independently and keep plain program contracts usable.
local function nested()
    local rate=S.define("Query","Rate")
    local result=S.define("Fact","Result")
    local direct=a.emit(result,rate())
    for _,body in ipairs({direct,scope:lower(direct,"quote")}) do
        local function quote(query,fact)
            return {entities={{id=1}},definitions={
                D.query(query,"","int",12),D.fact(fact,"amount:int"),
                D.command("Write","",{body}),
            }}
        end
        for _,other in ipairs({quote(S.define("Query","Rate"),result),
                quote(rate,S.define("Fact","Result"))}) do
            check.rejects("foreign declaration",E.open,arg[1],other)
            check.rejects("foreign declaration",function() S.catalog():compile(other) end)
        end
        for _,rules in ipairs({quote(rate,result),quote("Rate","Result")}) do
            local s=E.open(arg[1],S.catalog():compile(rules))
            check.command(s,1,"Write",{})
            check.equal("published rate",check.only(s,"Result").amount,12)
        end
    end
end
nested()

local changed=R.redirect(book,credit,"amount",redirect)
run(R.redirect(changed,"Credit","amount",{Late={priority=2,where=true,value=1}}))
check.equal("unmodified game",E.open(arg[1],book):query(1,"Credit.allowed",{5}),0)

-- The same identity check applies to direct host calls and their probes,
-- including peers that reuse a session's admitted signatures.
local function host_calls()
    local query=S.define("Query","Available")
    local foreign=S.define("Query","Available")
    local send=S.define("Action","Dispatch")
    local wrong=S.define("Action","Dispatch")
    local spec=D.compose(book,{definitions={
        D.query(query,"amount:int","bool",a.invoke("Credit.allowed",amount)),
        D.command(send,"amount:int",{a.invoke(credit,amount)}),
    }})
    local original=E.open(arg[1],spec)
    for _,s in ipairs({original,original:fork(),original:restore(original:save()),original:replay()}) do
        local before=s:save()
        check.equal("host decision",s:query(1,query,{amount=2}),1)
        check.rejects("foreign declaration",s.query,s,1,foreign,{2})
        check.rejects("foreign declaration",s.probe,s,1,{{command=wrong,args={2}}})
        check.rejects("foreign declaration",s.submit,s,1,wrong,{amount=2})
        check.unchanged("wrong host operation",s,before)
        assert(s:submit(1,send,{amount=2}))
        check.equal("host credit",check.only(s,"Gain").amount,2)
    end
end
host_calls()
