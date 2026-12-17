-- Run a rotating hand across real work resolution, changing answer authority
-- and short-lived evidence. The final guard fires after the whole transfer.
local a=require("lua.author")
local D=require("lua.standard.definition")
local one,two=a.ref(1),a.ref(2)
local from,to=a.arg("from"),a.arg("to")
local item,roll=a.var("item"),a.var("roll")
local function deal()
    local left=a.list(a.ref(3),a.ref(4),a.ref(5))
    local right=a.list(a.ref(6),a.ref(7),a.ref(8))
    return D.command("Deal","",{a.set(one,"hand",left),a.set(two,"hand",right)})
end

local function delivery()
    return D.procedure("Ship","from:ref to:ref",{
        a.let("hand",a.get(from,"hand")),
        a.let("item",a.choose("card",a.controller(),a.var("hand"))),
        a.let("roll",a.sample(0,255)),
        a.let("marker",a.create()),
        a.batch({
            a.set(from,"hand",a.erase(a.var("hand"),item)),
            a.set(to,"hand",a.append(a.get(to,"hand"),item)),
            a.set(to,"score",a.add(a.get(to,"score"),roll)),
        }),
        a.retire(a.var("marker")),
        a.let("confirmation",a.enqueue(to,"Confirm",item)),a.link(item),
        a.emit("Delivered",item,to,roll,a.get(to,"hand"),a.id(a.var("marker")),a.var("confirmation")),
        a.emit("Close"),
        a.guard(a.negate(a.get(one,"blocked")),"late refusal"),
    })
end

return function(mode,seed)
    local history={mode=mode,retain={Delivered="match",Accepted="match"}}
    if mode~="inspection" then
        history.periods={round={begins="Open",ends="Close"}}
        history.limits={Temporary="round"}
    end
    local entities={}
    for id=1,8 do entities[id]={id=id} end
    return {entities=entities,seed=seed,history=history,
        fields={{"hand","list",0,membership={exclusive="seat"}},{"score","int",0},{"blocked","bool",false}},
        definitions={
            D.fact("Open",""),D.fact("Close",""),D.fact("Temporary","cards:list"),
            D.fact("Delivered","card:ref owner:ref roll:int hand:list marker:id confirmation:event"),
            deal(),delivery(),
            D.procedure("Confirm","card:ref",{a.emit("Accepted",a.arg("card"),a.controller())}),
            D.fact("Accepted","card:ref owner:ref"),
            D.query("Linked","card:ref","event_list",a.linked_work(a.list(a.arg("card")))),
            D.command("Send","from:ref to:ref",{
                a.emit("Open"),a.emit("Temporary",a.get(from,"hand")),
            },"event",a.enqueue(from,"Ship",from,to)),
            D.command("Resolve","",{a.resolve()}),
            D.interrupt("Pass","",{a.transfer(a.actor())}),
            D.interrupt("Block","enabled:bool",{a.set(one,"blocked",a.arg("enabled"))}),
        }}
end
