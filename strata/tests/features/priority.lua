-- Test independent multiplayer authority. Passes must survive a checkpoint
-- without allowing fresh work or changed participation to inherit old consent.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local P=require("lua.standard").Priority
local root=a.ref(4)
local participants=require("lua.standard").Participants.define("Pilot",{
    seats={1,2,3},eligible=function(seat) return a.get(seat,"enabled") end,
})
local players=a.invoke("Pilot.eligible")
local windows=P.windows("Window",{scope=root})
local cycle=P.define("Round",{
    scope=root,participants=players,first=1,windows=windows,
    drained={a.emit("Drained")},
})
local function add()
    return {a.queue(a.actor(),"Count",a.actor()),a.invoke("Round.respond")}
end
local book=D.compose({
    fields={{"value","int",0},{"enabled","bool",true},{"total","int",0},{"reply","bool",false}},
    entities={{id=1,value=1},{id=2,value=2},{id=3,value=3},{id=4}},
    definitions={
        D.fact("Drained",""),D.fact("Signal",""),
        D.command("Submit","",{a.guard(a.invoke("Round.hasPriority"),"wrong holder"),unpack(add())}),
        D.command("Nest","",{a.invoke(windows.enter,a.publish("Signal")),unpack(add())}),
        D.command("Disable","who:ref",{a.set(a.arg("who"),"enabled",false)}),
        D.command("Withdraw","",{a.cancel()}),
        D.command("Reassign","",{a.invoke("Round.refresh")}),
        D.command("ReplyOnce","",{a.set(root,"reply",true)}),
        D.procedure("Count","seat:ref",{
            a.set(root,"total",a.add(a.get(root,"total"),a.get(a.arg("seat"),"value"))),
        }),
        D.query("Size","","int",a.queued()),D.query("Top","","event",a.work_at(1)),
    },
    rules={D.rule("after","RespondOnLast","Round.PassRecorded",{
        a.when(a.both(a.get(root,"reply"),a.eq(a.arg("count"),3)),{
            a.set(root,"reply",false),unpack(add()),
        }),
    })},
},participants,cycle,windows.library)

local function pass(s,...)
    for _,player in ipairs({...}) do
        assert(s:query(player,"Round.canPass",{})==1)
        assert(s:submit(player,"Round.pass",{}))
    end
end

local function nested(s)
    local meta=s:record("Priority","Round")
    assert(meta.receipt=="Round.PassRecorded" and not s:submit(1,meta.pass,{}))
    assert(s:submit(1,"Submit",{}))
    local old=s:query(1,"Top",{})
    local before=s:save()
    assert(not s:submit(1,meta.pass,{}) and s:save()==before)
    pass(s,2)
    s=s:restore(s:save())
    assert(s:submit(3,"Nest",{}) and s:get(4,meta.passed)==0)
    pass(s,1,2)
    assert(s:get(4,"total")==0)
    pass(s,3)
    assert(s:get(4,"total")==3 and s:get(4,"Window.depth")==1)
    pass(s,2,3,1)
    assert(s:get(4,"Window.depth")==0 and s:query(1,"Top",{})==old)
    pass(s,2,3,1)
    assert(s:get(4,"total")==4 and #s:events("Drained")==1)
    assert(s:query(2,meta.canPass,{})==0 and s:save()==s:replay():save())
end

local function resized(s)
    assert(s:submit(1,"Submit",{}))
    pass(s,2)
    assert(s:submit(3,"Disable",{2}))
    pass(s,3)
    assert(s:get(4,"total")==0)
    pass(s,1)
    assert(s:get(4,"total")==1 and s:save()==s:replay():save())
end

local function removed(s)
    assert(s:submit(1,"Submit",{}))
    pass(s,2)
    assert(s:submit(1,"Disable",{3}) and s:query(3,"Round.canPass",{})==0)
    assert(s:submit(1,"Reassign",{}))
    pass(s,1,2)
    assert(s:get(4,"total")==1 and s:save()==s:replay():save())
end

local function withdrawn(s)
    assert(s:submit(1,"Submit",{}) and s:submit(2,"Submit",{}))
    pass(s,3)
    assert(s:submit(2,"Withdraw",{}))
    pass(s,1,2)
    assert(s:get(4,"total")==0)
    pass(s,3)
    assert(s:get(4,"total")==1 and s:save()==s:replay():save())
end

local function intervention(s)
    assert(s:submit(1,"Submit",{}) and s:submit(1,"ReplyOnce",{}))
    pass(s,2,3,1)
    assert(s:query(1,"Size",{})==2 and s:get(4,"total")==0)
    pass(s,2,3,1)
    assert(s:query(1,"Size",{})==1 and s:get(4,"total")==1)
end

withdrawn(S.open(arg[1],book))
removed(S.open(arg[1],book))
nested(S.open(arg[1],book))
resized(S.open(arg[1],book))
intervention(S.open(arg[1],book))
