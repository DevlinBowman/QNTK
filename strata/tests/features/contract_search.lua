-- A host can first ask for an index after play has begun. Compare cold and
-- warm answers across rollback, retirement, replay and historical projections.
local a=require("lua.author")
local D=require("lua.standard.definition")
local H=require("lua.standard.history")
local field=require("lua.standard.membership.field")
local C=require("tests.contracts.check")
local item,value=a.arg("item"),a.arg("value")
local function recorded(row,subject)
    return a.both(a.eq(row:field("value"),7),a.eq(row:at(subject,"price"),7))
end
local marked=H.occurred({event="Sale",by="item",during=H.current("Start"),where=recorded},item)
local s=require("lua.strata").open(arg[1],{
    entities={{id=1},{id=2},{id=3,aisle=2},{id=4},{id=5,aisle=2}},
    fields={{"price","int",0},{"aisle","int",1},field("stock",{}),{"raw","list",0}},
    definitions={
        D.fact("Sale","item:ref value:int"),
        D.fact("Start",""),
        D.command("Begin","",{a.emit("Start")}),
        D.command("Sell","item:ref value:int fail:bool",{
            a.set(item,"price",value),a.emit("Sale",item,value),
            a.guard(a.negate(a.arg("fail")),"abort"),
        }),
        D.command("Stock","",{a.set(a.ref(1),"stock",a.list(a.ref(4),a.ref(3)))}),
        D.command("Drop","item:ref",{a.retire(item)}),
        D.command("Add","",{},"ref",a.create()),
        H.query("Total","item:ref",{
            event="Sale",by="item",match=item,during=H.current("Start"),reduce="sum",
            value=function(row) return row:at(item,"price") end,
        }),
        D.query("EverSold","item:ref","bool",H.occurred({event="Sale",by="item",identity="ref"},item)),
        D.query("ThisPeriod","item:ref","bool",H.occurred({
            event="Sale",by="item",during=H.current("Start"),
        },item)),
        D.query("AnyNine","item:ref","bool",H.occurred({
            event="Sale",by="item",where=function(row) return a.eq(row:field("value"),9) end,
        },item)),
        H.query("FirstPrice","item:ref",{
            event="Sale",reduce="count",where=function(row)
                return a.eq(row:at(item,"price"),7)
            end,
        }),
        D.query("Recorded","item:ref","bool",marked),
    },
})
local function sell(id,price)
    local since=s:event()
    assert(s:submit(1,"Sell",{id,price,false}))
    local _,event=C.only(s,"Sale",since)
    return event
end
local first=sell(3,7)
C.equal("opening required",s:query(1,"Recorded",{3}),0)
assert(s:submit(1,"Begin",{}))
sell(5,7)
local second=sell(3,7)
local third=sell(3,9)
C.equal("price at publication",s:query(1,"Recorded",{3}),1)
local function inspect()
    local before=s:save()
    C.equal("any time",s:query(1,"EverSold",{3}),1)
    C.equal("not recorded",s:query(1,"EverSold",{4}),0)
    C.equal("indexed current",s:query(1,"ThisPeriod",{5}),1)
    C.equal("matching argument",s:query(1,"AnyNine",{3}),1)
    C.equal("other subject",s:query(1,"AnyNine",{5}),0)
    C.equal("historical predicate",s:query(1,"FirstPrice",{3}),3)
    C.equal("sum of historical prices",s:query(1,"Total",{3}),16)
    C.list("single index",s:find("aisle",2),{3,5})
    C.list("intersection",s:find("price",7,"aisle",2),{5})
    C.list("default bucket",s:find("aisle",1,"price",0),{1,2,4})
    C.list("history by subject",s:events("Sale",nil,nil,"item",3),{first,second,third})
    C.list("history by amount",s:events("Sale",first,second,"value",7),{s:events("Sale")[2],second})
    C.unchanged("trusted reads",s,before)
end
inspect()
C.command(s,1,"Sell",{5,9,true},"abort")
inspect()
local branch=s:fork()
assert(branch:submit(1,"Stock",{}))
C.list("membership owners",branch:find("stock",3),{1})
C.list("membership isolation",s:find("stock",3),{})
assert(not pcall(s.find,s,"raw",1))
assert(not pcall(s.find,s,"stock",3,"price",7))
assert(not pcall(s.events,s,"Sale",nil,nil,"absent",3))
assert(s:submit(1,"Drop",{3}))
C.list("live after retirement",s:entities(),{1,2,4,5})
C.list("independent fork",branch:entities(),{1,2,3,4,5})
C.list("remove from live intersection",s:find("price",9,"aisle",2),{})
C.list("retired history",s:events("Sale",nil,nil,"item",3),{first,second,third})
local added=assert(s:submit(1,"Add",{}))
C.list("indexed creation",s:find("price",0),{1,2,4,added})
C.list("live after creation",s:entities(),{1,2,4,5,added})
s=C.recover(s)
C.list("restored live objects",s:entities(),{1,2,4,5,added})
C.list("restore empty bucket",s:find("price",9),{})
C.list("restore archived history",s:events("Sale",first,third,"item",3),{second,third})
assert(s:submit(1,"Begin",{}))
C.equal("no historical subject",s:query(1,"FirstPrice",{added}),0)
C.equal("closed bucket",s:query(1,"ThisPeriod",{5}),0)
C.equal("prior bucket",s:query(1,"EverSold",{5}),1)
C.equal("new interval",s:query(1,"Recorded",{5}),0)
