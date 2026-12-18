-- Follow a paid declaration and an independent copy through opposite
-- settlement orders. Packet, work, payment and chain answer different questions.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local T,Declaration=S.Timing,S.Declaration
local work=a.arg("work")
local profile=T.define{activation=T.Requested,execution=T.Queued,interruption=T.Open,allowance={true}}
local price=S.Payment.Resource{
    operation="Spend",subject=a.actor(),amount=1,balance=a.get(a.actor(),"fuel"),
}
local order=Declaration.define("Order",{
    profiles={Later=profile},timing="Later",source=a.actor(),
    payment=S.Payment.All{payer=a.actor(),source=a.actor(),terms={price}},
    work={proc="Deliver",controller=a.actor(),args={}},
})

local function book(mode)
    return S.compose({entities={{id=1,fuel=3},{id=2}},fields={{"fuel","int",0}},
        history={mode=mode,retain={Delivered="match",Unrelated="match"}},definitions={
            D.procedure("Spend","who:ref amount:int",{
                a.set(a.arg("who"),"fuel",a.sub(a.get(a.arg("who"),"fuel"),a.arg("amount"))),
            }),
            D.scope(D.procedure("Deliver","",{
                a.invoke("Step"),a.guard(a.eq(a.prompt("confirm",a.controller(),0,1),1),"declined"),
                a.invoke("Step"),
            }),"chain"),
            D.scope(D.procedure("Step","",{a.emit("Delivered")}),"chain"),
            D.fact("Delivered",""),D.fact("Unrelated",""),
            D.interrupt("Interrupt","",{a.emit("Unrelated")}),
            D.command("Copy","work:event",{},"event",a.copy_at(work)),
            D.command("Cancel","work:event",{a.cancel_at(work)}),
            D.command("Run","work:event",{a.resolve_at(work)}),
            D.query("Packet","event:event","event",a.packet_of(a.arg("event"))),
            D.query("Source","work:event","event",a.copied_from(work)),
            D.query("Caused","event:event work:event","bool",a.caused_by(a.arg("event"),work)),
        }},S.Payment.library({"Spend"}),order)
end

local function check(s,event,packet)
    local ctx=s:context(event)
    assert(ctx.packet==packet and s:packet_of(event)==packet)
    assert(s:query(1,"Packet",{event})==packet)
    assert(s:ancestry(event).packet==packet)
    assert(ctx.work==s:work_of(event))
    return ctx
end

local function inspect(s,original,copy,id)
    local d=assert(Declaration.inspect(s,1,"work",original))
    assert(d.request==id and d.status=="admitted" and d.packet==id)
    assert(s:query(1,"Declaration.by.work",{original})==d.commitment)
    assert(s:query(1,"Declaration.by.work",{copy})==0)
    local other=Declaration.outcome(s,1,copy)
    assert(other.packet==copy and not other.declaration and not other.earning)
    for _,key in ipairs({"request","payment","commitment","push","work","finish"}) do
        check(s,d[key],id)
    end
    assert(#s:events("Payment.committed")==1 and s:get(1,"fuel")==2)
    assert(not Declaration.inspect(s,1,"work",copy))
    assert(s:query(1,"Source",{copy})==original and s:packet_of(copy)==copy)
    assert(s:query(1,"Caused",{copy,original})==1)
end

local function settle(s,item,packet)
    assert(s:submit(1,"Run",{item}))
    local pending=s:work_state(item)
    assert(pending.status=="suspended")
    check(s,pending.transition,packet)
    check(s,pending.request,packet)
    local first=s:latest("Delivered").event
    local previous=check(s,first,packet)
    assert(previous.work==item and previous.chain~=0)
    assert(s:submit(1,"Interrupt",{}))
    check(s,s:latest("Unrelated").event,0)
    local bytes=s:save()
    s=s:restore(bytes)
    assert(not s:answer(1,s:pending(1),0) and s:save()==bytes)
    assert(s:answer(1,s:pending(1),1))
    local last=check(s,s:latest("Delivered").event,packet)
    assert(last.work==item and last.chain~=previous.chain)
    local state=s:work_state(item)
    assert(state.status=="resolved")
    check(s,state.completion,packet)
    return s
end

local function disclosure(s,sequence,copy)
    local Player,bind=require("lua.player"),require("lua.viewer")
    local field=S.View.facts("deliveries","Delivered",function() return {} end)
        :withReceipts{causes=function(call,actor) return actor==1 and call.name=="Step" end}
    local permitted=S.View.facts("linked","Delivered",function() return {} end)
        :withReceipts{packets=function(opening,actor)
            return actor==1 and opening.kind=="copy"
        end}
    local surface={disclosure="legal",candidates={},fields={field,permitted}}
    for actor=1,2 do
        local state=assert(Player.read(bind(s,actor,surface))).state
        local rows=state.view.deliveries
        for i,row in ipairs(state.view.linked) do
            local links=row.evidence.packets
            if actor==1 and sequence[i<=2 and 1 or 2]==copy then
                assert(#links==1 and links[1].direct)
                local members=S.View.packetMembers(surface,state,links[1].occurrence)
                assert(#members.linked==2 and #members.deliveries==0)
            else assert(#links==0) end
        end
        assert(#rows==4)
        for _,row in ipairs(rows) do
            local evidence=row.evidence
            assert(not evidence.packet and not evidence.work)
            assert(#evidence.causes==(actor==1 and 1 or 0))
        end
    end
end

local function run(mode)
    local base=Session.open(arg[1],book(mode))
    assert(base:submit(1,"Order.play",{}))
    local original=base:inputsAt(base:events("Declaration.pushed")[1],"Declaration.pushed").work
    local id=Declaration.inspect(base,1,"work",original).request
    local copy=assert(base:submit(1,"Copy",{original}))
    inspect(base,original,copy,id)
    local cancelled=base:fork()
    assert(cancelled:submit(1,"Cancel",{original}))
    check(cancelled,cancelled:work_state(original).transition,id)
    assert(cancelled:work_state(copy).status=="pending")
    for _,sequence in ipairs({{original,copy},{copy,original}}) do
        local s=base:fork()
        for _,item in ipairs(sequence) do s=settle(s,item,item==copy and copy or id) end
        for _,host in ipairs({s,s:restore(s:save()),s:replay()}) do
            inspect(host,original,copy,id)
            disclosure(host,sequence,copy)
            for i,event in ipairs(host:events("Delivered")) do
                local owner=sequence[i<=2 and 1 or 2]
                assert(check(host,event,owner==copy and copy or id).work==owner)
            end
        end
    end
end
-- Declaring an opening belongs to the operation itself.
local function rejected(program,reason,rules)
    local ok,msg=pcall(Session.open,arg[1],{entities={{id=1}},definitions={program},rules=rules})
    assert(not ok and tostring(msg):find(reason,1,true))
end
rejected(D.query("Check","","event",a.packet_anchor()),"read only program")
rejected(D.interrupt("Jump","",{},"event",a.packet_anchor()),"packet anchor requires")
rejected(D.command("Plain","",{}),"packet anchor requires",{
    D.rule("after","Watch","Plain",{a.let("owner",a.packet_anchor())}),
})

local steps={a.undertake({a.let("x",1)})}
assert(a.lower(steps)[1].op=="packet")
rejected(D.command("Plain","",{}),"undertaking requires",{
    D.rule("after","Watch","Plain",steps),
})
rejected(D.admit(D.query("Read","","int",1),steps),"undertaking requires")

run("inspection")
run("replay")
