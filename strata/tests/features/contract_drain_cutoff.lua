-- A stop during delivery must close each tracked sibling exactly once.
-- An untracked scheduler still honors the stop without inventing claims.
local a=require("lua.author")
local S=require("lua.standard")
local T=S.Timing
local C=require("tests.contracts.check")
local D=require("lua.standard.definition")
local root=a.ref(1)
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}
local function channel(tracked)
    local listener={
        event="Ring",name="Listen",family="Receiver",subject=root,
        prepare={a.emit("Prepared")},
        members=function() return a.list(root,a.ref(2),a.ref(3)) end,
        controller=function() return root end,key=function() return 1 end,
        arguments=function() return {} end,
    }
    return {profile=profile,admission=tracked,fact="Ticket",listeners={listener},
        deliver=function(_,receipt)
            local steps={a.emit("Delivered",receipt),a.set(root,"closed",true)}
            if tracked then steps[#steps+1]=T.lapse(receipt) end
            return steps
        end}
end
local function run(tracked)
    local book={entities={{id=1},{id=2},{id=3}},fields={{"closed","bool",false}},
        routes={D.route("Receiver",1,"Enabled")},definitions={
            D.query("Enabled","","bool",true),D.fact("Ring",""),D.fact("Prepared",""),
            D.fact("Delivered","ticket:event"),D.command("Begin","",{a.emit("Ring")}),
        }}
    local scheduler=T.events("Dispatch",book,{
        scope=root,active=a.negate(a.get(root,"closed")),channels={channel(tracked)},
    })
    local s=require("lua.strata").open(arg[1],S.compose(book,T.library{},scheduler))
    C.command(s,1,"Begin",{})
    local tickets=s:events("Ticket")
    C.equal("three captures",#tickets,3)
    C.equal("first delivered",C.only(s,"Delivered").ticket,tickets[1])
    assert(s:position(s:events("Prepared")[1])<s:position(tickets[1]))
    local claims=s:events("Timing.claimed")
    C.equal("closed captures",#claims,tracked and 3 or 0)
    for i,id in ipairs(claims) do
        local claim=s:inputsAt(id,"Timing.claimed")
        C.equal("one disposition per ticket",claim.capture,tickets[i])
        C.equal("stopped siblings",claim.stopped,i==1 and 0 or 1)
    end
    C.command(s,1,"Begin",{})
    C.equal("inactive capture",#s:events("Ticket"),3)
    C.recover(s)
end
run(true)
run(false)
