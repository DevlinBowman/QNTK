-- Group event bindings by an independent ordering authority. Interrupt a
-- decision and check that each original source and controller survives replay.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local T=require("lua.standard").Timing
local a=require("lua.author")
local one,two=a.ref(1),a.ref(2)
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.OwnerOrder}

local function channel(roster)
    local listener={
        name="Listen",event="Signal",family="Sensor",subject=one,owners=roster,
        members=function() return a.list(a.ref(3),a.ref(4),a.ref(5),a.ref(6),a.ref(4)) end,
        source=function(member) return a.get(member,"producer") end,
        key=function() return 1 end,
        owner=function(member) return a.get(member,"owner") end,
        controller=function(_,member) return a.get(member,"controller") end,
        arguments=function(item,source,controller,cause,owner)
            return {a.id(item),a.id(source),controller,cause,owner}
        end,
    }
    return {
        profile=profile,fact="Captured",listeners={listener},
        params="member:id source:id controller:ref cause:event owner:ref",
        deliver=function(read)
            return {T.admit(profile,{
                controller=read("controller"),proc="Pay",activation=read("cause"),
                earning={binding=read("member"),source=read("source"),subject=a.id(read("owner"))},
            })}
        end,
    }
end

local function game(roster)
    local account=a.controller()
    local book={
        fields={{"owner","ref",1},{"controller","ref",1},{"producer","ref",1},{"score","int",0}},
        entities={{id=1},{id=2},{id=3},{id=4,owner=2},{id=5,controller=2},{id=6,owner=2,controller=2}},
        definitions={
            D.fact("Signal",""),D.query("Exists","","bool",true),
            D.command("Send","",{a.emit("Signal")}),
            D.interrupt("Change","",{
                a.set(a.ref(3),"owner",two),a.set(a.ref(3),"controller",two),
                a.set(a.ref(3),"producer",two),a.set(a.ref(6),"controller",one),
            }),
            D.query("Top","","event",a.work_at(1)),
            D.command("Next","",{a.resolve()}),
            D.procedure("Pay","",{a.set(account,"score",a.add(a.get(account,"score"),1))}),
        },
        routes={D.route("Sensor",1,"Exists")},
    }
    local events=T.events("Dispatch",book,{scope=one,channels={channel(roster)}})
    return D.compose(book,T.library{Listen=profile},events)
end

local function answer(s,actor,first,second)
    local request=assert(s:pending(actor))
    local metadata=s:record("TimingOrder",request.name)
    assert(metadata.scheduler=="Dispatch" and metadata.ordering==T.OwnerOrder)
    assert(not s:pending(3-actor) and #s:events("Captured")==0)
    assert(#request.choices==2 and request.choices[1]==first and request.choices[2]==second)
    assert(not s:answer(actor,request,3-actor))
    assert(s:answer(actor,request,second))
end

local s=S.open(arg[1],game(a.list(two,one,two)))
assert(s:submit(1,"Send",{}))
assert(s:submit(2,"Change",{}))
answer(s,2,4,6)
s=s:restore(s:save())
answer(s,1,3,5)
assert(#s:events("Captured")==4)
for _,member in ipairs({3,5,4,6}) do
    local work=s:query(1,"Top",{})
    local earned=assert(T.inspect(s,1,work))
    assert(earned.binding==member and earned.source==1 and earned.cause==s:events("Signal")[1])
    assert(earned.subject==(member%2==0 and 2 or 1) and earned.controller==(member>4 and 2 or 1))
    assert(s:submit(1,"Next",{}))
end
assert(s:get(1,"score")==2 and s:get(2,"score")==2 and s:save()==s:replay():save())
local incomplete=S.open(arg[1],game(a.list(one)))
local before=incomplete:save()
local ok,why=incomplete:submit(1,"Send",{})
assert(not ok and why=="ordering owner outside roster" and incomplete:save()==before)
assert(not pcall(game,nil))
