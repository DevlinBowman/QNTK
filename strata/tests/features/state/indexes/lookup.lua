-- Compare native indexes with independent live scans after mutations, rollbacks, reconstruction and paused work.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local target,n=a.arg("target"),a.arg("n")
local second,third=a.ref(2),a.ref(3)

local function probes(defs,key,kind)
    local params="value:"..kind
    local value=a.arg("value")
    local matches=a.eq(a.get(a.var("item"),key),value)
    defs[#defs+1]=D.query("Any."..key,params,"bool",a.has_value(key,value))
    defs[#defs+1]=D.query("Find."..key,params,"list",a.lookup(key,value))
    defs[#defs+1]=D.query("Scan."..key,params,"list",a.filter(a.entities(),"item",matches))
end

local function make()
    local defs={
        D.command("Put","target:ref n:int",{a.set(target,"group",n),a.set(target,"flag",a.lt(n,0))}),
        D.command("Swap","",{a.batch({
            a.set(second,"group",a.get(third,"group")),a.set(third,"group",a.get(second,"group")),
        })}),
        D.command("Spawn","",{},"ref",a.create()),
        D.command("Remove","target:ref",{a.retire(target)}),
        D.command("Pause","",{a.set(second,"group",1),a.set(second,"group",a.prompt("pick",a.actor(),-1,1))}),
        D.command("Undo","",{a.retract("Put",a.history("Put"))}),
        D.procedure("Change","",{
            a.set(second,"group",-1),a.set(second,"group",0),a.set(second,"group",1),
            a.set(third,"owner",second),a.retire(third),
            a.let("new",a.create()),a.set(a.var("new"),"group",1),
        }),
        D.procedure("Deny","",{a.invoke("Change"),a.deny("declined")}),
        D.procedure("Block","",{a.invoke("Change"),a.guard(false,"blocked")}),
        D.command("Catch","",{a.guard(a.negate(a.attempt("Deny")),"expected denial")}),
        D.command("Fail","",{a.discard(a.attempt("Block")),a.discard(a.div(1,0))}),
        D.command("Later","",{a.guard(a.attempt("Change"),"attempt"),a.guard(false,"later")}),
        D.command("Fault","",{a.invoke("Change"),a.discard(a.div(1,0))}),
        D.command("Go","",{a.invoke("Change")}),
    }
    local pair="n:int flag:bool"
    local test=a.both(a.eq(a.get(a.var("id"),"group"),n),a.eq(a.get(a.var("id"),"flag"),a.arg("flag")))
    defs[#defs+1]=D.query("FindPair",pair,"list",a.lookup_pair("group",n,"flag",a.arg("flag")))
    defs[#defs+1]=D.query("ScanPair",pair,"list",a.filter(a.entities(),"id",test))
    probes(defs,"group","int")
    probes(defs,"flag","bool")
    probes(defs,"owner","ref")
    return S.open(arg[1],{fields={{"group","int",0},{"flag","bool",false},{"owner","ref",1}},
        entities={{id=1},{id=2,group=1},{id=3,group=-1,flag=true,owner=2}},definitions=defs})
end

local function verify(s)
    s:clear_lookups() -- Compare the derived index itself even after a rollback at the same revision.
    local function compare(key,value)
        local indexed=s:query_items(1,"Find."..key,{value})
        local scan=s:query_items(1,"Scan."..key,{value})
        assert(table.concat(indexed,",")==table.concat(scan,","),key)
        assert(s:query(1,"Any."..key,{value})==(#scan>0 and 1 or 0),key)
    end
    for i=-1,2 do
        compare("group",i)
        for flag=0,1 do
            local indexed=s:query_items(1,"FindPair",{i,flag})
            local scan=s:query_items(1,"ScanPair",{i,flag})
            assert(table.concat(indexed,",")==table.concat(scan,","))
        end
    end
    for i=0,1 do compare("flag",i) end
    for i=1,2 do compare("owner",i) end
end

local function nested()
    local s=make()
    verify(s)
    local before=s:save()
    local results=s:probe(1,{{command="Go"},{command="Later"},{command="Fault"},{command="Fail"}})
    assert(results[1].ok and results[2].reason=="later" and results[3].status=="invalid")
    assert(results[4].reason=="blocked" and before==s:save())
    verify(s)
    for _,name in ipairs({"Fail","Fault","Later"}) do
        assert(not s:submit(1,name,{}) and before==s:save())
        verify(s)
    end
    assert(s:submit(1,"Catch",{}))
    verify(s)
    local branch=s:fork()
    assert(branch:submit(1,"Go",{}))
    verify(branch)
    verify(s)
    assert(branch:save()==branch:replay():save())
    verify(branch:restore(branch:save()))
end

local function timeline()
    local s=make()
    assert(s:submit(1,"Put",{2,-1}) and s:submit(1,"Undo",{}))
    verify(s)
    assert(s:submit(1,"Pause",{}))
    s=s:restore(s:save())
    verify(s)
    assert(s:answer(1,s:pending(1),0))
    assert(s:submit(1,"Swap",{}))
    verify(s)
    for i=1,60 do
        local fresh=assert(s:submit(1,"Spawn",{}))
        verify(s)
        assert(s:submit(1,"Put",{fresh,(i%3)-1}))
        if i%2==0 then assert(s:submit(1,"Remove",{fresh})) end
        verify(s)
    end
    local replay=s:replay()
    verify(replay)
    assert(s:save()==replay:save())
end

local function presence()
    local s=S.open(arg[1],{entities={{id=1},{id=2},{id=3}},fields={{"bucket","int",0}},definitions={
        D.query("Any","n:int","bool",a.has_value("bucket",n)),
        D.command("Mark","",{a.set(second,"bucket",4)}),
        D.command("Forget","",{a.retire(second)}),
        D.query("Merge","","list",a.merge_ids(a.list(a.ref(1),third),a.list(second,third))),
        D.command("Invalid","",{a.discard(a.merge_ids(a.list(third,second),a.empty()))}),
    }})
    assert(table.concat(s:query_items(1,"Merge",{}),",")=="1,2,3")
    local before=s:save()
    assert(not s:submit(1,"Invalid",{}) and s:save()==before)
    assert(s:query(1,"Any",{4})==0 and s:submit(1,"Mark",{}))
    assert(s:query(1,"Any",{4})==1 and s:submit(1,"Forget",{}))
    assert(s:query(1,"Any",{4})==0 and s:query(1,"Any",{0})==1)
end

presence()
nested()
timeline()
