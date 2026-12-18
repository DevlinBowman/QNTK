-- Exercise the public assembly path with two actions, a shared transitive
-- dependency, response priority, a private target choice and retained evidence.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local Session=require("lua.strata")
local Player=require("lua.player")
local X=S.Symbols
local count=0
local size=X.define("Query","Size")
local unit=X.define("Query","UnitValue")
local value=X.executable("Query","Value",{
    build=function(self) return D.query(self,"","int",a.add(size(),unit())) end,
})
local target=X.define("Selector","Subject",{result=X.define("Concept","Object")})
local mark=X.define("Action","Mark")
local other=X.define("Action","Other")

local function build(policy)
    local graph=X.catalog{settlement=policy}
    graph:provide(size,function()
        count=count+1
        return {definitions={D.query(size,"","int",2),D.query(unit,"","int",3)}}
    end,unit)
    local unused=X.define("Query","Unused")
    graph:provide(unused,function() error("unused provider") end)
    local gate=X.executable("Query","Gate",{
        build=function(self) return D.query(self,"","bool",true) end,
    })
    local prerequisite=graph:scope(X.define("Ability","Test")):lower({query=gate},"requires")
    assert(prerequisite.query=="Gate")
    local chosen=S.Targets.bind("chosen",target)
    local command=S.Targets.command(graph,mark,{
        targets={chosen},items=function() return a.list(a.ref(3),a.ref(4)) end,
        apply={a.emit("Marked",chosen,value())},defer=false,
    })
    local hidden=S.Targets.command(graph,other,{targets={},apply={a.emit("Marked",a.actor(),value())}})
    return graph:compile(S.compose({
        entities={{id=1},{id=2},{id=3},{id=4}},
        definitions={D.fact("Marked","item:ref n:int")},
    },command,hidden))
end

local function public(s,actor)
    local viewer=require("lua.viewer")(s,actor,{disclosure="legal",candidates=S.Targets.offers(s,actor,{mark})})
    return assert(Player.read(viewer))
end

local function check(s,work)
    local info=S.Declaration.outcome(s,1,work)
    assert(info.declaration.status=="admitted" and not info.declaration.payment)
    assert(info.declaration.command=="Mark.commit" and info.declaration.procedure=="Mark.resolve")
    assert(info.control.initial==1 and info.work==work and not info.issue)
    local event=assert(s:events("Marked")[1])
    assert(info.packet==info.declaration.request and s:packet_of(event)==info.packet)
    local inputs=s:inputsAt(event,"Marked")
    assert(inputs.n==5 and inputs.item==3 and s:work_of(event)==work)
    assert(#X.usedBy(s,value)==2 and #X.usedBy(s,unit)==1)
end

local desk=S.Prefabs.stack("Desk",{scope=a.ref(4),participants=a.list(a.ref(1),a.ref(2)),first=1})
local book=build(desk)
assert(count==1)
local s=Session.open(arg[1],book)
assert(s:defines("Gate") and not s:defines("Unused") and #public(s,2).rows==0)
local page=public(s,1)
assert(#page.rows==1 and page.rows[1].name=="Mark")
local picks=assert(page:choices(page.rows[1]))
assert(#picks.routes==2 and picks.routes[1].data.value~=3)
assert(page:submit(picks.routes[1]))
local work=S.Pending.items(s,1,desk)[1].work
assert(#s:events("Marked")==0 and not s:submit(1,desk.pass,{}))
assert(s:submit(2,desk.pass,{}) and s:submit(1,desk.pass,{}))
check(s:restore(s:save()),work)

local queue=S.Prefabs.queue("Inbox")
local auto=Session.open(arg[1],build(queue))
assert(count==2 and auto:submit(1,"Mark.play",{3}))
assert(#S.Pending.items(auto,1,queue)==0)
check(auto,auto:work_of(auto:events("Marked")[1]))

-- Explicit libraries and several declarations using the same profile can
-- be nested. An unrelated profile with the same label remains a conflict.
local function shared()
    local T=S.Timing
    local profile=T.define{activation=T.Requested,execution=T.Immediate,interruption=T.Exclusive,allowance={true}}
    local function order(name)
        return S.Declaration.define(name,{
            profiles={Now=profile},timing="Now",source=a.actor(),work={proc="Deliver",controller=a.actor(),args={}},
        })
    end
    local pair=S.compose(order("First"),order("Second"))
    local ready=S.compose({entities={{id=1}},definitions={D.procedure("Deliver","",{})}},
        pair,S.Declaration.library(),T.library({Now=profile}))
    local game=Session.open(arg[1],ready)
    assert(game:submit(1,"First.play",{}) and game:submit(1,"Second.play",{}))
    assert(#game:events("Declaration.finished")==2)
    assert(not pcall(S.compose,pair,T.library({Now=T.define(profile)})))
end
shared()

local function missing()
    local graph=X.catalog()
    local primary=X.define("Query","Installed")
    local absent=X.define("Query","Absent")
    graph:provide(primary,function() return D.query(primary,"","int",1) end,absent)
    local ok,reason=pcall(graph.compile,graph,{definitions={D.query("Use","","int",absent())}})
    assert(not ok and reason:find("provider did not define Query.Absent",1,true))
end
missing()
