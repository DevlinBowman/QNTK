-- One declared publication drives mandatory treatment and listener delivery.
-- The trigger, its captured receipt and the last sibling have distinct owners.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local C=require("tests.contracts.check")
local Session=require("lua.strata")
local T=S.Timing
local function fact(name) return S.Symbols.define("Fact",name) end
local mark,tail,earned=fact("Mark"),fact("Tail"),fact("Earned")
local root=a.ref(1)
local function due(id) return a.get(id,"dirty") end
local repair=S.Settlement.define("Repair",{
    scope=root,on={{event=mark,subject=root}},
    consequence={when=due,treatments={{name="Reset",where=due,
        apply=function(id) return {a.set(id,"dirty",false)} end}}},
})
local function book(signal)
    return S.compose({entities={{id=1}},fields={{"dirty","bool",false}},
        routes={D.route("Sensor",1,"Enabled")},definitions={
            D.query("Enabled","","bool",true),D.fact(signal,""),D.fact(tail,""),
            D.command("Publish","",{a.set(root,"dirty",true),
                a.together({a.emit(signal),a.emit(tail)})}),
        }},repair)
end
C.rejects("foreign declaration",Session.open,arg[1],book(fact("Mark")))
local base=book(mark)
local function listener(event)
    return {event=event,name="Read",family="Sensor",subject=root,
        members=function() return a.list(root) end,controller=function() return root end,
        key=function() return 1 end,arguments=function() return {} end}
end
local channel={
    profile=T.define{activation=T.Event,execution=T.Immediate,interruption=T.Exclusive,ordering=T.Stable},
    listeners={listener(mark)},fact=earned,admission=true,deliver=function(_,receipt) return {
        T.lapse(receipt),
        a.guard(a.negate(due(root)),"delivered early"),a.emit("Delivered"),
    } end,
}
local function schedule()
    return T.events("Send",base,{scope=root,settlement=repair,channels={channel}})
end
local events=schedule()
local game=S.Symbols.catalog():compile(S.compose(base,events,T.library({}),{definitions={D.fact("Delivered","")}}))
local s=Session.open(arg[1],game)
C.command(s,1,"Publish",{})
local function verify(session)
    assert(session:record("Settlement","Repair").triggers.Mark=="Repair.on.Mark")
    local _,settled=C.only(session,"Repair.settled")
    C.only(session,"Delivered",settled)
    assert(session:get(1,"Send.tail")==0)
    for _,signal in ipairs({mark,tail,earned}) do
        local _,event=C.only(session,signal.name)
        assert(session:occurrence(event).symbol==signal.id)
    end
    local _,receipt=C.only(session,"Earned")
    local capture=T.inspectCapture(session,1,receipt)
    assert(capture.channel=="Earned" and capture.status=="lapsed")
    local rules={}
    for _,row in ipairs(S.Symbols.usedBy(session,mark)) do rules[row.id]=true end
    assert(rules["Rule.Repair.on.Mark"] and rules["Rule.Send.capture.Mark"])
end
verify(s)
verify(C.recover(s))
verify(s:replay())
local duplicate={profile=channel.profile,fact="Earned"}
C.rejects("duplicate capture fact",T.events,"Test",base,{channels={channel,duplicate}})
channel.listeners={listener("Mark"),listener(fact("Mark")),listener(mark)}
C.rejects("foreign declaration",schedule)
