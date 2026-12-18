-- A rewrite refers to two independent operations. Both handles must survive
-- lowering, provider discovery and admission even when their signatures agree.
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local function operation(name) return S.define("Operation",name) end
local first,nextOp=operation("Collect"),operation("Return")
local order=S.define("Action","Change")
local graph=S.catalog()
local scope=graph:scope(order)
local function game(change,source,destination)
    return {entities={{id=1}},definitions={
        D.procedure(source,"",{}),D.procedure(destination,"",{}),
        D.command(order,"",{change}),
    }}
end
for _,change in ipairs({a.rewrite(first,nextOp),a.rewrite_at(a.work_at(1),first,nextOp)}) do
    for _,step in ipairs({change,scope:lower(change,"change")}) do
        C.rejects("foreign declaration",Session.open,arg[1],game(step,first,operation("Return")))
        C.rejects("foreign declaration",Session.open,arg[1],game(step,operation("Collect"),nextOp))
        assert(Session.open(arg[1],game(step,first,nextOp)))
    end
end
C.rejects("foreign declaration",Session.open,arg[1],
    game(a.discard(a.history(nextOp)),first,operation("Return")))

local function build(indexed,scoped)
    local g=S.catalog()
    local target=S.executable("Operation","Return",{build=function(self)
        return D.procedure(self,"",{a.emit("Returned")})
    end})
    local change=indexed and a.rewrite_at(a.work_at(1),first,target) or a.rewrite(first,target)
    if scoped then change=g:scope(order):lower(change,"change") end
    local changeBook=g:compile{entities={{id=1}},definitions={
        D.procedure(first,"",{}),D.fact("Returned",""),
        D.command("Post","",{a.queue(a.actor(),first)}),
        D.command(order,"",{change}),
        D.command("Finish","",{a.resolve()}),
    }}
    return Session.open(arg[1],changeBook),target
end
for _,indexed in ipairs({true,false}) do
    for _,scoped in ipairs({true,false}) do
        local s,target=build(indexed,scoped)
        C.command(s,1,"Post",{})
        C.command(s,1,"Change",{})
        local resumed=C.recover(s)
        C.command(resumed,1,"Finish",{})
        for _,session in ipairs({resumed,resumed:replay()}) do
            local _,event=C.only(session,target.name)
            assert(session:occurrence(event).symbol==target.id)
            C.only(session,"Returned")
            local uses=S.usedBy(session,target)
            assert(#uses==1 and uses[1].id==order.id)
        end
    end
end

-- Names on operations that read or edit work are real program references.
-- A field and a parameter with the same spelling remain independent.
local function named()
    local game=S.catalog():compile{entities={{id=1}},fields={{"Return","int",2}},definitions={
        D.procedure(first,"Return:int",{}),D.procedure(nextOp,"Return:int",{}),
        D.command("Select","",{a.queue(a.actor(),"Collect",a.get(a.actor(),"Return"))}),
        D.command("Update","",{a.retarget("Collect","Return",3),a.rewrite("Collect","Return")}),
        D.query("Queued","","bool",a.matching("Return")),
        D.query("Count","","int",a.event_count("Return")),
        D.command("Run","",{a.resolve()}),
    }}
    local s=Session.open(arg[1],game)
    local users=S.usedBy(s,nextOp)
    assert(#users==3)
    assert(users[1].id=="Command.Update" and users[1].site=="rewrite.replacement")
    assert(users[2].site=="matching" and users[3].site=="event_count")
    C.command(s,1,"Select",{})
    C.command(s,1,"Update",{})
    assert(s:query(1,"Queued",{})==1 and s:query(1,"Count",{})==0)
    C.command(s,1,"Run",{})
    assert(s:query(1,"Queued",{})==0 and s:query(1,"Count",{})==1)
    assert(C.only(C.recover(s),"Return").Return==3)
end
named()
