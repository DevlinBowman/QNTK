-- Exercise the same group through author expressions, host inspection, interrupted delivery and rollback.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local e=a.arg("event")
local actor=a.actor()
local function game()
    return D.compose({entities={{id=1}},fields={{"count","int",0}},definitions={
        D.fact("First",""),D.fact("Second",""),
        D.ability("Combo","",{},"event",a.invoke("Strike")),
        D.command("Cast","",{},"event",a.invoke("Combo")),
        D.interrupt("Interrupt","",{},"event",a.publish("Other")),
        D.fact("Other",""),
        D.query("Latest","","event",a.history("Second")),
        D.query("Owner","event:event","event",a.action_of(e)),
        D.query("Enclosing","event:event","event",a.chain_of(e)),
        D.query("FirstOf","event:event","event",a.group_member(a.group_of(e),1)),
        D.query("Size","event:event","int",a.group_size(e)),
    },rules={
        D.rule("after","React","First",{
            a.guard(a.seen("Second"),"incomplete"),
            a.guard(a.eq(a.group_member(a.group_of(a.anchor()),2),a.history("Second")),"wrong sibling"),
            a.set(actor,"count",1),
            a.guard(a.eq(a.prompt("continue",actor,0,1),1),"declined"),
        }),
        D.rule("after","Observe","Second",{
            a.guard(a.eq(a.get(actor,"count"),1),"wrong order"),
            a.set(actor,"count",2),
        }),
    }},R.action("Strike",{requires={},apply={},result="event",
        value=a.publication({a.emit("First"),a.emit("Second")})}))
end

local function paused()
    local s=S.open(arg[1],game())
    local before=s:save()
    assert(s:probe(1,{{command="Cast"}})[1].status=="waiting" and s:save()==before)
    assert(s:submit(1,"Cast",{}) and s:get(1,"count")==1)
    local second=s:query(1,"Latest",{})
    local c=s:context(second)
    local first=s:group_member(c.publication,1)
    assert(c.count==2 and c.ordinal==2 and c.chain~=0 and c.action~=0 and c.chain~=c.action)
    assert(c.action_finish==0 and c.chain_finish==0)
    assert(s:context(first).ordinal==1 and s:context(c.publication).ordinal==0)
    assert(s:query(1,"FirstOf",{second})==first and s:query(1,"Size",{first})==2)
    assert(s:query(1,"Owner",{first})==c.action and s:query(1,"Enclosing",{second})==c.chain)
    assert(not pcall(s.group_member,s,c.publication,0) and not pcall(s.group_member,s,c.publication,3))
    assert(not pcall(s.group_member,s,second,1) and not pcall(s.context,s,1))
    local other=s:submit(1,"Interrupt",{})
    assert(s:context(other).chain==0 and s:context(other).action==0)
    local bytes=s:save()
    s=s:restore(bytes)
    local offer=s:pending(1)
    assert(not s:answer(1,offer,0) and s:save()==bytes)
    assert(s:answer(1,offer,1)==c.publication and s:get(1,"count")==2)
    for _,host in ipairs({s,s:fork(),s:restore(s:save()),s:replay()}) do
        local after=host:context(second)
        assert(after.action==c.action and after.chain==c.chain and after.publication==c.publication)
        assert(host:entry(host:position(after.action_finish)).name=="Strike")
        assert(host:entry(host:position(after.chain_finish)).name=="Combo")
        assert(host:context(after.action_finish).action==c.action)
        assert(s:save()==host:save())
    end
end

local function wide()
    local facts={}
    for n=1,64 do facts[n]=a.emit("Point",n) end
    local spec={entities={{id=1}},fields={{"count","int",0}},definitions={
        D.fact("Point","n:int"),
        D.scope(D.command("Many","",{},"event",a.publication(facts)),"chain"),
        D.command("None","",{},"event",a.publication({a.when(false,facts)})),
        D.command("Fail","",{a.together({a.emit("Point",1),a.guard(false,"blocked")})}),
        D.command("Reject","",{a.together(facts),a.guard(false,"later")}),
    },rules={D.rule("after","Increment","Point",{
        a.guard(a.eq(a.event_count("Point"),64),"partial publication"),
        a.set(actor,"count",a.add(a.get(actor,"count"),1)),
        a.guard(a.eq(a.get(actor,"count"),a.arg("n")),"out of order"),
    })}}
    local s=S.open(arg[1],spec)
    local before=s:save()
    for command,reason in pairs({Fail="blocked",Reject="later"}) do
        local result,why=s:submit(1,command,{})
        assert(not result and why==reason and before==s:save())
    end
    local none=s:submit(1,"None",{})
    assert(none==0 and s:context(none).count==0)
    local group=assert(s:submit(1,"Many",{}))
    local c=s:context(group)
    assert(c.count==64 and c.chain_finish~=0 and c.action==0 and s:get(1,"count")==64)
    for n=1,64 do
        local fact=s:group_member(group,n)
        assert(s:context(fact).ordinal==n and s:entry(s:position(fact)).args[1]==n)
    end
    local branch=s:replay(2)
    assert(not pcall(branch.context,branch,group))
    assert(branch:submit(1,"Many",{})~=group)
    assert(not pcall(branch.group_member,branch,group,1))
    spec.definitions[2].scope="action"
    local different=S.open(arg[1],spec)
    assert(not pcall(different.restore,different,s:save()))
end

local function inline()
    local spec=game()
    table.insert(spec.definitions,D.command("Immediate","",{a.emit("First"),a.emit("Second")}))
    local s=S.open(arg[1],spec)
    local result,why=s:submit(1,"Immediate",{})
    assert(not result and why=="incomplete" and s:size()==0)
end

local function admission()
    for _,step in ipairs({a.set(actor,"count",0),a.discard(a.prompt("wait",actor,0,1)),
        a.together({a.emit("First")}),a.discard(a.invoke("Strike")),a.discard(a.publish("First"))}) do
        local spec=game()
        table.insert(spec.definitions,D.command("Bad","",{a.together({step})}))
        assert(not pcall(S.open,arg[1],spec))
    end
    local spec=game()
    table.insert(spec.definitions,D.ability("Bad","",{a.together({a.emit("First")})}))
    assert(not pcall(S.open,arg[1],spec))
end

paused()
wide()
inline()
admission()
