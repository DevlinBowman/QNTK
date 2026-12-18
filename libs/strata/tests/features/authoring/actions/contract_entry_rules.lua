-- A warehouse replaces stock. Two independent declarations read the
-- same original quantity, and only a committed replacement leaves evidence.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local replace=S.Symbols.define("Operation","Replace")
local target=a.arg("target")
local stock=a.get(target,"stock")
local replacement=S.Rule "Replacement" {
    on=replace,when=a.lt(0,stock),publish="Replaced",fields={target=target,old=stock},
}
local excess=S.Symbols.executable("Query","Excess",{
    build=function(self) return D.query(self,"amount:int","bool",a.lt(3,a.arg("amount"))) end,
})
local surplus=S.Rule "Surplus" {
    on=replace,when=excess(stock),publish="RemovedSurplus",fields={quantity=stock},
}
local graph=S.Symbols.catalog()
local op=D.procedure(replace,"target:ref",{a.set(target,"stock",0)})
local original=op.body
local function compile(rules)
    return graph:compile {
        fields={{"stock","int",4}},entities={{id=1}},rules=rules,
        definitions={op,D.command("Go","accept:bool",{
            a.invoke(replace,a.actor()),a.guard(a.arg("accept"),"rejected"),
        })},
    }
end

local function rejected(message,fn)
    local ok,err=pcall(fn)
    assert(not ok and tostring(err):find(message,1,true),tostring(err))
end
rejected("unknown rule field",function() S.Rule "Bad" {extra=true} end)
local function invalid(owner,value)
    return compile({S.Rule "Invalid" {
        on=owner,when=a.lt(0,stock),publish="Invalidated",fields={value=value},
    }})
end
rejected("unknown argument",function() invalid(replace,a.arg("other")) end)
rejected("unknown field",function() invalid(replace,a.get(target,"missing")) end)
rejected("missing operation",function() invalid(S.Symbols.define("Operation","Replace"),target) end)

local function check(s)
    assert(s:get(1,"stock")==0)
    assert(#s:events("Replaced")==1 and #s:events("RemovedSurplus")==1)
    local e=assert(s:latest("Replaced"))
    assert(e.inputs.old==4 and e.inputs.target==1)
    assert(s:latest("RemovedSurplus").inputs.quantity==4)
    local app=s:occurrence(s:packet_of(e.event)).application
    assert(app.owner==replace.id and app.definition==replacement.id)
    assert(S.Symbols.describe(s,replacement).contract.publish==replacement.publish.name)
end

for i=1,2 do
    local s=Session.open(arg[1],compile({replacement,surplus}))
    assert(not s:submit(1,"Go",{false}))
    assert(s:get(1,"stock")==4 and #s:events("Replaced")==0 and #s:events("RemovedSurplus")==0)
    assert(s:submit(1,"Go",{true}))
    assert(s:submit(1,"Go",{true}))
    check(s)
    check(s:restore(s:save()))
    check(s:replay())
    assert(op.body==original and #original==2)
end

-- A command can be supplied solely by a rule's typed dependency.
local shipment=S.Symbols.define("Action","Ship")
local shipping=S.Rule "Shipping" {
    on=shipment,when=a.lt(0,a.arg("count")),publish="Shipped",fields={units=a.arg("count")},
}
local deliveries=S.Symbols.catalog()
deliveries:provide(shipment,function()
    return {definitions={D.command(shipment,"count:int",{})}}
end)
local session=Session.open(arg[1],deliveries:compile {entities={{id=1}},rules={shipping}})
assert(session:submit(1,"Ship",{3}))
local notice=assert(session:latest("Shipped"))
assert(notice.inputs.units==3 and notice.application.definition==shipping.id)
