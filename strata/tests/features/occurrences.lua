-- An authored takeback or counterfactual branch must never silently select a different receipt.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local payer=a.ref(1)
local item=a.arg("receipt")
local function amount(event) return a.event_arg("Paid",event,"amount") end
local defs={
    D.command("Earlier","",{}),
    D.command("Undo","",{a.retract("Earlier",a.history("Earlier"))}),
    D.command("Pay","n:int",{},"event",a.publish("Paid",a.arg("n"))),
    D.command("Pair","",{a.emit("Paid",11),a.emit("Paid",29)}),
    D.fact("Paid","amount:int"),
    D.command("Credit","receipt:event",{a.set(payer,"value",amount(item))}),
    D.command("Literal","n:int",{a.set(payer,"value",a.arg("n"))}),
    D.command("Remember","receipt:event",{a.set(payer,"saved",item)}),
    D.command("Deferred","receipt:event",{a.queue(payer,"Use",item)}),
    D.procedure("Use","receipt:event",{a.set(payer,"value",amount(item))}),
    D.command("Settle","",{a.resolve()}),
    D.query("Older","","event",a.history("Paid",2)),
    D.query("Transient","","event",a.anchor()),
    D.query("Saved","","int",amount(a.get(payer,"saved"))),
    D.query("Value","receipt:event","int",amount(item)),
}
local function open()
    return S.open(arg[1],{entities={{id=1}},fields={{"value","int",0},{"saved","event",0}},definitions=defs})
end

local function collision()
    local s=open()
    assert(s:submit(1,"Earlier",{}) and s:submit(1,"Pair",{}))
    local payment=s:query(1,"Older",{})
    assert(s:position(payment)==4 and payment==s:event(4))
    assert(not s:submit(1,"Credit",{4}) and not pcall(s.query,s,1,"Transient",{}))
    local free=s:fork()
    assert(s:submit(1,"Credit",{payment}))
    local prior=s:save()
    local ok,why=s:submit(1,"Undo",{})
    assert(not ok and why:find("stale event") and s:save()==prior)
    assert(not pcall(s.replay,s,1) and s:get(1,"value")==11)
    assert(s:replay():save()==prior)
    assert(free:submit(1,"Literal",{payment}) and free:submit(1,"Undo",{}))
    assert(free:get(1,"value")==payment and free:entry(4).args[1]==29)
    assert(not pcall(free.position,free,payment) and not free:submit(1,"Credit",{payment}))
    assert(free:query(1,"Value",{free:event(4)})==29)
    assert(free:save()==free:replay():save())
end

local function prefix()
    local s=open()
    local receipt=assert(s:submit(1,"Pay",{7}))
    assert(s:submit(1,"Earlier",{}) and s:submit(1,"Pair",{}))
    assert(s:submit(1,"Remember",{receipt}) and s:submit(1,"Deferred",{receipt}))
    local branch=s:replay(2)
    assert(branch:query(1,"Saved",{})==7 and branch:save()==branch:replay():save())
    assert(s:submit(1,"Undo",{}))
    s=s:restore(s:save())
    assert(s:query(1,"Saved",{})==7 and s:submit(1,"Settle",{}) and s:get(1,"value")==7)
    local nextReceipt=assert(s:submit(1,"Pay",{53}))
    assert(s:submit(1,"Earlier",{}) and s:submit(1,"Credit",{nextReceipt}))
    assert(s:submit(1,"Undo",{}) and s:get(1,"value")==53)
    assert(s:query(1,"Value",{nextReceipt})==53 and s:replay():save()==s:save())
end

local function omitted()
    local s=open()
    local old=assert(s:submit(1,"Pay",{23}))
    local branch=s:replay(1)
    branch=branch:restore(branch:save())
    local fresh=assert(branch:submit(1,"Pay",{37}))
    assert(old~=fresh and not branch:submit(1,"Credit",{old}))
    assert(branch:query(1,"Value",{fresh})==37 and branch:save()==branch:replay():save())
end

collision()
prefix()
omitted()
