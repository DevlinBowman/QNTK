-- An overloaded sensor earns a signal before cleanup changes its operator and
-- retires it. A rulebook may retain the signal or require a live source.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local T=S.Timing
local a=require("lua.author")
local engine=require("lua.strata")
local root,sensor=a.ref(1),a.ref(3)
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}

local function cleanup(item)
    return {
        a.set(item,"operator",root),
        a.discard(a.prompt("confirm",root,0,1)),
        a.retire(item),
    }
end

local function channel(retain)
    local listener={name="Monitor",event="Alert",family="Sensor",subject=a.arg("source"),
        active=function(item) return a.live(item) end,
        members=function(item) return a.list(item) end,
        controller=function(item) return a.get(item,"operator") end,
        key=function() return 1 end,
        arguments=function(_,item,controller,cause) return {a.id(item),controller,cause} end,
    }
    return {profile=profile,admission=true,fact="Observed",params="source:id operator:ref cause:event",
        listeners={listener},deliver=function(read,receipt)
            local source=read("source")
            local authorized=a.either(retain,a.exists(source))
            return {
                a.guard(a.negate(a.invoke("Cleanup.busy")),"early delivery"),
                a.when(authorized,{T.admit(profile,{
                    proc="Deliver",controller=read("operator"),activation=read("cause"),capture=receipt,
                    earning={binding=source,source=source,subject=source},
                })}),
                a.when(a.negate(authorized),{T.lapse(receipt)}),
            }
        end}
end

local function game(retain)
    local cleanupRule=S.Settlement.define("Cleanup",{
        scope=root,on={{event="Alert",subject=a.arg("source")}},
        condition=S.Condition.define("Overload",{where=function(read) return read("overload") end}),
        treatments={{name="Decommission",where=function() return true end,apply=cleanup}},
    })
    local book=D.compose({
        fields={{"operator","ref",1},{"overload","bool",false}},
        entities={{id=1},{id=2},{id=3,operator=2}},
        routes={D.route("Sensor",1,"Enabled")},
        definitions={
            D.query("Enabled","","bool",true),D.fact("Alert","source:ref"),D.fact("Sibling",""),
            D.command("Observe","",{a.emit("Alert",sensor)}),
            D.command("Trip","",{a.set(sensor,"overload",true),a.emit("Alert",sensor)}),
            D.command("Group","",{a.set(sensor,"overload",true),a.together({a.emit("Alert",sensor),a.emit("Sibling")})}),
            D.procedure("Deliver","",{a.guard(a.eq(a.controller(),a.ref(2)),"wrong operator")}),
            D.command("Run","",{a.resolve()}),
        },
    },T.library{},cleanupRule)
    return D.compose(book,T.events("Dispatch",book,{scope=root,settlement=cleanupRule,channels={channel(retain)}}))
end

local function exercise(retain,command)
    local s=engine.open(arg[1],game(retain))
    local initial=s:save()
    assert(s:probe(1,{{command=command}})[1].status=="waiting" and s:save()==initial)
    assert(s:submit(1,command,{}))
    local capture=assert(s:events("Observed")[1],"missing observation during cleanup")
    assert(T.inspectCapture(s,1,capture).status=="captured" and not s:pending(2))
    local before=s:save()
    s=s:restore(before)
    assert(not s:answer(2,s:pending(1),1) and s:save()==before)
    assert(s:answer(1,s:pending(1),1))
    assert(s:query(1,"Overload.at",{3,s:events("Alert")[1]})==1)
    local result=T.inspectCapture(s,1,capture)
    assert(s:position(result.claim)>s:position(s:events("Cleanup.settled")[1]))
    if retain then
        local receipt=T.inspect(s,1,result.work)
        assert(receipt.source==3 and receipt.controller==2 and receipt.cause==s:events("Alert")[1])
        assert(s:submit(1,"Run",{}))
    else
        assert(result.status=="lapsed" and not result.work)
    end
    assert(s:save()==s:replay():save())
end
for _,command in ipairs({"Trip","Group"}) do
    exercise(true,command)
    exercise(false,command)
end
local s=engine.open(arg[1],game(false))
assert(s:submit(1,"Observe",{}) and #s:events("Cleanup")==0)
assert(T.inspectCapture(s,2,s:events("Observed")[1]).status=="admitted" and s:submit(1,"Run",{}))
