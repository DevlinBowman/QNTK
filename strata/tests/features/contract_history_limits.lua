-- Compare inline totals at both signed limits. A failed reduction
-- read must leave the sibling, recorded values and retained prefix intact.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local H=S.History
local function measure(expr)
    return D.query("Total","","int",expr)
end
local function book(total,policy)
    return {history=policy,entities={{id=1}},definitions={
        D.fact("Value","amount:int"),D.fact("Start",""),D.fact("Finish",""),
        D.command("Append","amount:int",{a.emit("Value",a.arg("amount"))}),
        D.command("Skip","",{}),D.interrupt("Other","",{}),total,
    }}
end
local function bad(member,reason)
    local ok,errors=engine.check(arg[1],book(measure({op="measure",name="Value",member=member})))
    C.equal("invalid measure",ok,false)
    assert(errors[1].message:find(reason,1,true),errors[1].message)
end
bad("other||||","unknown history measure")
bad("sum||amount||Finish","invalid measure period")
bad("count|||Start|Start","invalid measure period")
local total=H.query("Total","",{event="Value",reduce="sum",value=function(row) return row("amount") end})
local roots={"Append","Total","Other"}
local policy={mode="replay",roots=roots}
local s=engine.open(arg[1],book(total,policy))
local ok,why=s:submit(1,"Skip",{})
assert(not ok and why:find("outside match roots",1,true),why)
for _,limit in ipairs({-2147483648,2147483647}) do
    local t=s:fork()
    assert(t:submit(1,"Append",{limit}))
    C.equal("extreme sum",t:query(1,"Total",{}),limit)
    local delta=limit<0 and -1 or 1
    assert(t:submit(1,"Append",{delta}))
    assert(t:submit(1,"Append",{delta}))
    local before=t:save()
    C.rejects("integer overflow",t.query,t,1,"Total",{})
    C.unchanged("failed read",t,before)
    C.equal("control",s:query(1,"Total",{}),0)
    local restored=t:restore(before)
    C.rejects("integer overflow",restored.query,restored,1,"Total",{})
end
local period={turn={begins="Start",ends="Finish"}}
for _,options in ipairs({{mode="inspection",roots=roots},{mode="inspection",periods=period}}) do
    C.recover(engine.open(arg[1],book(total,options)))
end
local limited={mode="replay",periods=period,retain={Value="turn"},limits={Value="turn"}}
local session=engine.open(arg[1],book(total,limited))
C.equal("specific lifetime",session:retention().Value.lifetime,"turn")
limited.limits.Value="other"
local valid,issues=engine.check(arg[1],book(total,limited))
assert(not valid and issues[1].message:find("host through turn",1,true))
