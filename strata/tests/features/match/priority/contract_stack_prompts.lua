-- Split authority between a stack controller, a priority holder and the
-- player named by an optional choice. Reuse the same prompt across owners.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one,two,desk=a.ref(1),a.ref(2),a.ref(3)
local players=a.list(one,two)
local seats=S.Symbols.define("Query","Player")
local graph=S.Symbols.catalog()
local function prompt(name,chooser)
    local owner=S.Symbols.define("Action",name)
    local scope=graph:scope(owner)
    local step=S.Selection.may("confirm",{a.emit("Accepted",a.controller())},chooser)
    return D.procedure(owner,"",{scope:lower(step,"confirm")})
end
local windows=S.Priority.windows("Session",{scope=desk,frame="current",depth="nesting"})
local policy={scope=desk,resolution={mode="one"},first=1,participants=players,holder="seat",passed="yielded",
    pass="Yield",respond="Reply",resolve="Run",reason="wait",active=true,windows=windows,
    afterDeclaration=function() return two end,afterDrain=function() return one end,
    accumulate=function(work) return a.matching_at(work,"Local") end,
    closed={a.emit("Closed")},
}
local function invalid(spec,expected)
    spec.participants=players
    local ok,why=pcall(S.Priority.define,"Invalid",spec)
    C.equal("invalid priority",ok,false)
    assert(why:find(expected,1,true),why)
end
invalid({},"missing priority scope")
invalid({scope=desk,beat={query="Tick"}},"expected a clock beat")
invalid({scope=desk,resolution={publishOnRemoval=true}},"early priority requires")
local early={controllerAt="removal",publishOnRemoval=true}
invalid({scope=desk,responders=function() return players end,resolution=early},"explicit successor")
local stack=S.Prefabs.stack("Desk",policy)
local game=graph:compile(S.compose({entities={{id=1},{id=2},{id=3}},definitions={
    D.fact("Accepted","owner:ref"),D.fact("Closed",""),D.fact("Opened",""),
    D.query(seats,"seat:ref","bool",a.contains(players,a.arg("seat"))),
    prompt("Local"),prompt("Remote",two),prompt("Invalid",desk),
    D.command("Outsider","",{a.invoke("Invalid")}),
    D.command("Begin","",{a.invoke(windows.enter,a.publish("Opened"))}),
    D.command("Ask","",{stack.declare("Remote")}),
    D.command("Self","",{stack.declare("Local")}),
    D.query("CanOffer","","bool",stack.canDeclare()),
}},stack,windows.library),{participant=seats,public=true})
local base=require("lua.strata").open(arg[1],game)
C.equal("custom pass",stack.pass,"Yield")
C.command(base,1,"Outsider",{},"expected a Player")
C.command(base,1,"Begin",{})
C.equal("open depth",base:get(3,"nesting"),1)
assert(base:get(3,"current")~=0)
local function pass(s,actor)
    C.command(s,actor,"Yield",{})
end
for _,command in ipairs({"Ask","Self"}) do
    local s=base:fork()
    C.command(s,1,command,{})
    C.equal("response seat",s:get(3,"seat"),2)
    local localChoice=command=="Self"
    C.equal("top-dependent permission",s:query(2,"CanOffer",{}),localChoice and 1 or 0)
    if not localChoice then C.command(s,2,"Ask",{},"wait") end
    pass(s,2)
    assert(s:submit(1,"Yield",{}))
    s=C.recover(s)
    local actor=localChoice and 1 or 2
    C.equal("private question",s:pending(3-actor),nil)
    local q=assert(s:pending(actor))
    C.equal("optional permission",q.requirement,"may")
    local skip=s:fork()
    assert(skip:decline(actor,skip:pending(actor)))
    C.equal("skipped effect",#skip:events("Accepted"),0)
    C.recover(skip)
    assert(s:answer(actor,q,1))
    C.equal("controller retained",C.only(s,"Accepted").owner,1)
    C.equal("authority on drain",s:get(3,"seat"),1)
    pass(s,1)
    pass(s,2)
    C.only(s,"Closed")
    C.equal("closed depth",s:get(3,"nesting"),0)
    C.recover(s)
end
