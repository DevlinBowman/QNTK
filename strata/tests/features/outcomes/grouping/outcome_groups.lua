-- Compare shipments to receipts without counting combinations of rows.
-- Retain progress across a question inside the second contributing action.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.content")
local S=require("lua.strata")

local function action(name,params,steps)
    return D.export(D.scope(D.procedure(name,params,steps),"action"))
end

local function book(field)
    local one,two,three=a.ref(1),a.ref(2),a.ref(3)
    local buyer=a.arg("buyer")
    return {entities={{id=1},{id=2},{id=3}},definitions={
        D.context(D.fact("Shipped","person:ref lot:int units:int"),{
            person={role="subject"},lot={},units={role="quantity"},
        }),
        D.context(D.fact("Received","buyer:ref batch:int count:int bonus:int"),{
            buyer={role="subject"},batch={},[field]={role="quantity"},
        }),
        D.fact("Summary","who:ref sent:int got:int rows:int"),
        action("Nested","",{a.emit("Shipped",one,1,100)}),
        action("Ship","",{
            a.invoke("Nested"),a.emit("Shipped",one,1,3),a.emit("Shipped",two,1,9),
            a.emit("Shipped",one,2,6),a.emit("Shipped",one,1,4),
        }),
        action("Receive","buyer:ref",{
            a.when(a.eq(buyer,three),{a.discard(a.prompt("check",a.actor(),0,1))}),
            a.emit("Received",buyer,1,2,5),a.emit("Received",buyer,1,1,3),
        }),
        D.export(D.procedure("Report","who:ref sent:int got:int rows:int",{
            a.emit("Summary",a.arg("who"),a.arg("sent"),a.arg("got"),a.arg("rows")),
        })),
        D.command("Start","",{a.invoke("Compare",a.list(one,three))}),
    }}
end

local shipment=C.capture("ship",a.invoke("Ship"))
local sent=shipment:outcomes("Shipped")
local arrival=C.capture("deliveries",a.invoke("Receive",a.var("buyer")))
local collect,received=arrival:collect("Received",a.arg("people"),"buyer")
local function compare(options)
    return sent:join(received,options):each("match",function(left,right)
        return {a.invoke("Report",left.first:role("subject"),left:sum(),right:sum(),right:count())}
    end)
end
local function by(row) return row:role("subject"),row:field("lot") end
local function rightBy(row) return row:role("subject"),row:field("batch") end
local ability=D.ability("Compare","people:list",{
    shipment:run(),collect,compare(),compare({by=by,rightBy=rightBy}),
    compare({mode="difference",by=by,rightBy=rightBy}),
    compare({mode="left"}),
})

local function check(field,total)
    local s=S.open(arg[1],C.install(book(field),ability))
    assert(s:submit(1,"Start",{}) and #s:events("Received")==2)
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),1))
    local rows=s:events("Summary")
    local function expect(i,...)
        local actual=s:entry(s:position(rows[i])).args
        assert(table.concat(actual,",")==table.concat({...},","),table.concat(actual,","))
    end
    assert(#rows==6 and #s:events("Received")==4)
    expect(1,1,13,total,2)
    expect(2,1,7,total,2)
    expect(3,2,9,0,0)
    expect(4,1,6,0,0)
    expect(5,1,13,total,2)
    expect(6,2,9,0,0)
    assert(s:save()==s:replay():save())
end
check("count",3)
check("bonus",8)
