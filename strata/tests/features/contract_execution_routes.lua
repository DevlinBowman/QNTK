-- A payment goes through a listener and a dispatch table. Check that the
-- published route, listener order and both history readers survive setup.
local a=require("lua.author")
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local H=require("lua.standard.history")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local function build()
    local tally=H.query("Total","",{event="Charge",reduce="count"})
    local seen=H.occurred({event="Charge",by="payer"},a.ref(1))
    local book=S.catalog():compile{entities={{id=1},{id=2}},fields={{"balance","int",10}},
        history={mode="replay",retain={Charge="match"}},definitions={
            D.fact("Charge","payer:ref"),
            D.query("Rate","","int",3),D.query("Other","","int",9),
            D.command("Pay","",{a.emit("Charge",a.ref(1))}),
            tally,D.query("Seen","","bool",seen),
        },routes={D.route("Price",1,"Rate")},rules={
            D.rule("after","Apply","Charge",{
                a.set(a.ref(1),"balance",a.sub(a.get(a.ref(1),"balance"),a.dispatch("Price",1))),
            }),
            D.rule("after","Record","Charge",{a.set(a.ref(2),"balance",a.get(a.ref(1),"balance"))}),
        }}
    return book,tally,seen
end

local function verify(s)
    C.equal("routed price",s:get(1,"balance"),7)
    C.equal("listener order",s:get(2,"balance"),7)
    C.equal("query reduction",s:query(1,"Total",{}),1)
    C.equal("inline reduction",s:query(1,"Seen",{}),1)
end

local function pay(book)
    local s=Session.open(arg[1],book)
    C.command(s,1,"Pay",{})
    verify(s)
    verify(C.recover(s))
end

local book=build()
pay(book)
local extended=D.compose(book,{routes={D.route("Price",2,"Other")}})
pay(extended)
extended.routes[2].definition="Rate"
C.rejects("route",Session.open,arg[1],extended)
pay(book)

local function reject(reason,change)
    local candidate,tally,seen=build()
    change(candidate,tally,seen)
    C.rejects(reason,Session.open,arg[1],candidate)
    assert(not Session.check(arg[1],candidate))
    C.rejects(reason,D.compose,candidate,{definitions={D.query("Extra","","int",0)}})
end

reject("route",function(b) b.routes[1].definition="Other" end)
reject("route",function(b) b.routes[1].key=2 end)
reject("route",function(b) b.routes={} end)
reject("Rate",function(b) b.definitions[2].body[1].inputs[1]=9 end)
reject("Apply",function(b) b.rules[1].body[1].inputs[2]=1 end)
reject("rule observation",function(b) b.rules[1],b.rules[2]=b.rules[2],b.rules[1] end)
reject("Record",function(b) table.remove(b.rules) end)
reject("Total",function(_,query) query.reduction.body={a.finish(8)} end)
reject("Seen",function(_,_,test) test.reduction={op="bool",value=0} end)
