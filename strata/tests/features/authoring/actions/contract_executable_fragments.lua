-- Composing declarations directly must install the same operations and
-- metadata as spelling out each build, including listeners and routes.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local function publish(name,value)
    return S.Symbols.executable("Library",name,{build=function() return value end})
end
local setup={entities={{id=1}}}
local one=a.ref(1)
local pieces={
    publish("Tracker",{fields={{"total","int",0}}}),
    publish("Visible",{expose={total="*"}}),
    publish("Catalog",{records={Rates={First={amount=3}}}}),
    publish("Signal",D.fact("Amount","value:int")),
    publish("Record",D.procedure("Record","",{a.emit("Amount",3)})),
    publish("Routes",{routes={D.route("Pay",1,"Record")}}),
    publish("Listeners",{rules={D.rule("after","Credit","Amount",{a.set(one,"total",a.arg("value"))})}}),
    publish("Start",{definitions={D.command("Start","",{a.dispatch("Pay",1)})}}),
}
local auto=D.compose(setup,unpack(pieces))
local explicit=D.compose(setup)
for _,declaration in ipairs(pieces) do
    local piece=declaration:build()
    if piece.kind then piece={definitions={piece}} end
    explicit=D.compose(explicit,piece)
end
local open=require("lua.strata").open
local s,control=open(arg[1],auto),open(arg[1],explicit)
for _,game in ipairs({s,control}) do
    C.command(game,1,"Start",{})
    C.equal("visible result",game:project(1,1,"total"),3)
    C.equal("rate record",game:record("Rates","First").amount,3)
    C.equal("routed occurrence",C.only(game,"Amount").value,3)
    C.recover(game)
end
C.unchanged("same compiled catalog",s,control:save())
local function invalid(value)
    local ok,why=pcall(D.compose,setup,publish("Bad",value))
    assert(not ok and why:find("expected rulebook fragment",1,true),tostring(why))
end
invalid(false)
invalid(pieces[1])
invalid({name="Blank",body={}})
invalid({name="Broken",kind="procedure"})
