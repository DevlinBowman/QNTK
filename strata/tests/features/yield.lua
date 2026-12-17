-- A zero bid participates in the auction. Passing skips only the binding and
-- its effects, even after delegation, interruption, rollback and restoration.
local a=require("lua.author")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local amount=a.prompt("bid",a.controller(),0,4)
local goods=a.offer("pick",a.controller(),a.lookup("lot",true))
local book={
    entities={{id=1},{id=2},{id=3,lot=true},{id=4,lot=true}},
    fields={{"lot","bool",false},{"locked","bool",false}},
    definitions={
        D.command("Closed","",{a.may("bid",a.prompt("closed",a.ref(2),1,0),{a.emit("Bid",a.var("bid"))})}),
        D.command("Impossible","",{a.discard(a.prompt("invalid",a.ref(2),1,0))}),
        D.command("Only","",{a.emit("Bid",a.forced(a.prompt("fixed",a.ref(2),0,0)))}),
        D.command("Open","",{},"event",a.enqueue(a.actor(),"Auction")),
        D.command("Run","",{a.resolve()}),
        D.procedure("Auction","",{
            a.may("amount",amount,{
                a.emit("Bid",a.var("amount")),
                a.may("item",goods,{a.emit("Pick",a.var("item"))}),
            }),
            a.guard(a.negate(a.get(a.ref(1),"locked")),"auction locked"),
            a.emit("Done"),
        }),
        D.interrupt("Audit","",{a.discard(a.prompt("comment",a.ref(1),0,4))}),
        D.interrupt("Transfer","",{a.transfer(a.ref(2))}),
        D.interrupt("Lock","",{a.set(a.ref(1),"locked",true)}),
        D.fact("Bid","amount:int"),D.fact("Pick","item:id"),D.fact("Done",""),
    },
}
local function invalid(body)
    local spec={entities={{id=1}},definitions={D.command("Bad","",body)}}
    assert(not pcall(engine.open,arg[1],spec))
end
invalid({a.may("value",1,{})})
invalid({a.may("value",a.forced(amount),{})})
invalid({a.may("value",amount,{}),a.discard(a.var("value"))})
invalid({a.may("value",goods,{a.discard(a.add(1,a.var("value")))})})

local base=engine.open(arg[1],book)
local closed=base:fork()
assert(not closed:submit(1,"Impossible",{}) and closed:diagnostic().code=="choice.bounds")
assert(closed:submit(1,"Closed",{}))
local snapshot=closed:save()
closed=closed:restore(snapshot)
local offer=assert(closed:pending(2))
assert(offer.declineOnly and offer.requirement=="may" and not closed:pending(1))
assert(not closed:answer(2,offer,1) and not closed:answer(2,offer,0) and closed:save()==snapshot)
assert(closed:decline(2,offer) and #closed:events("Bid")==0 and closed:save()==closed:replay():save())
local fixed=base:fork()
assert(fixed:submit(1,"Only",{}) and not fixed:pending(2))
local reply
for index=1,fixed:size() do
    local row=fixed:entry(index)
    if row.kind=="answer" then reply=row end
end
assert(reply and reply.member=="forced" and reply.actor==2 and reply.args[1]==0)
local request=fixed:entry(reply.parent)
assert(request.kind=="request" and request.name=="fixed" and request.actor==1)
assert(#fixed:events("Bid")==1 and fixed:save()==fixed:replay():save())
local work=assert(base:submit(1,"Open",{}))
assert(base:submit(1,"Run",{}))
local bid=assert(base:pending(1))
assert(bid.requirement=="may" and bid.min==0 and not base:pending(2))
local locked=base:fork()
assert(locked:submit(2,"Lock",{}))
local saved=locked:save()
assert(not locked:decline(1,locked:pending(1)) and locked:save()==saved)
assert(base:submit(1,"Transfer",{}) and base:submit(2,"Audit",{}))
base=base:restore(base:save())
local audit=assert(base:pending(1))
saved=base:save()
assert(audit.requirement=="must" and not base:pending(2) and not base:decline(1,audit))
assert(base:diagnostic().code=="input.required" and base:save()==saved)
assert(base:answer(1,audit,0))
local current=assert(base:pending(2))
assert(current.requirement=="may" and current.id==bid.id and not base:pending(1))
saved=base:save()
assert(not base:decline(1,current) and not base:decline(2,bid) and not base:answer(2,current,-1))
assert(base:save()==saved)
local function verify(s)
    assert(#s:events("Done")==1 and s:work_state(work).status=="resolved")
    assert(s:save()==s:replay():save())
end
local passed=base:fork()
local nextRow=passed:size()+1
assert(passed:decline(2,current))
local row=passed:entry(nextRow)
assert(row.kind=="decline" and row.actor==2 and row.parent==bid.id and #row.args==0)
assert(#passed:events("Bid")==0)
verify(passed)

assert(base:answer(2,current,0))
local zero=base:entry(nextRow)
assert(zero.kind=="answer" and zero.parent==bid.id and zero.args[1]==0)
assert(#base:events("Bid")==1)
base=base:restore(base:save())
local choice=assert(base:pending(1))
assert(choice.requirement=="may" and choice.choices[1]==3 and not base:pending(2))
local skip=base:fork()
assert(skip:decline(1,choice) and #skip:events("Pick")==0)
verify(skip)
assert(base:answer(1,choice,4))
assert(base:entry(base:position(base:events("Pick")[1])).args[1]==4)
verify(base)
