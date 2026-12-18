-- Verify that the same proposal can serve viability and full diagnostics without replaying a branch.
-- Actor, arguments, request kind, session and revision must partition all retained decisions.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local n=a.arg("n")
local spec={entities={{id=1},{id=2}},fields={{"value","int",0}},definitions={
    D.command("Use","n:int",{
        a.guard(a.eq(a.get(a.actor(),"value"),n),"wrong value","n"),
        a.set(a.actor(),"value",a.add(n,1)),
    }),
    D.command("Wait","",{a.discard(a.prompt("pick",a.actor(),0,1))}),
    D.query("Equal","n:int","bool",a.eq(a.get(a.actor(),"value"),n)),
    D.query("Members","n:int","list",a.lookup("value",n)),
}}
local use={command="Use",args={1}}
local good={command="Use",args={0}}
local wait={command="Wait"}

local function decisions()
    local s=S.open(arg[1],spec)
    local before=s:save()
    local mask=s:viability(1,{use,use,good,wait})
    assert(not mask[1] and not mask[2] and mask[3] and mask.waiting[4])
    local rows=s:probe(1,{use,good,wait})
    assert(rows[1].reason=="wrong value" and rows[1].parameter=="n" and rows[1].effective==1)
    assert(rows[2].ok and rows[3].status=="waiting")
    local stats=s:lookup_stats()
    assert(stats.evaluated==3 and stats.reused==4 and stats.retained==3)
    rows[1].reason="tampered"
    assert(s:probe(1,{use})[1].reason=="wrong value")
    assert(not s:submit(1,"Use",{1}) and s:save()==before)
    assert(s:probe(2,{good})[1].ok and s:lookup_stats().evaluated==4)
    assert(not s:probe(1,{{query="Use",args={0}}})[1].ok)
    assert(s:fork():lookup_stats().retained==0 and s:restore(before):lookup_stats().retained==0)
    assert(s:submit(1,"Use",{0}))
    assert(s:lookup_stats().retained==0 and not pcall(s.probe,s,1,{use},0))
    assert(s:viability(1,{use})[1] and not s:viability(2,{use})[1])
    assert(s:save()==s:replay():save())
end

local function queries()
    local s=S.open(arg[1],spec)
    local list=s:query_items(1,"Members",{0})
    assert(#list==2 and s:lookup_stats().evaluated==1)
    list[1]=99
    assert(s:query_items(1,"Members",{0})[1]==1 and s:lookup_stats().evaluated==1)
    assert(s:query(1,"Equal",{0})==1 and s:query(1,"Equal",{0})==1)
    assert(s:lookup_stats().evaluated==2)
    local members=s:query(1,"Members",{n=0})
    assert(#members==2 and members[1]==1 and members[2]==2)
    members[2]=99
    assert(s:query_items(1,"Members",{0})[2]==2 and s:lookup_stats().evaluated==2)
    assert(s:submit(1,"Use",{0}) and s:query(1,"Equal",{0})==0)
    assert(s:query_items(1,"Members",{0})[1]==2 and s:query(2,"Equal",{0})==1)
end

local function bounded()
    local s=S.open(arg[1],spec)
    local rows={}
    for i=1,4096 do rows[i]={command="Use",args={i}} end
    assert(#s:viability(1,rows)==4096 and s:lookup_stats().retained==4096)
    s:probe(1,{rows[1],good,rows[1]})
    local stats=s:lookup_stats()
    assert(stats.retained==4096 and stats.reused==2 and stats.evaluated==4097)
    s:probe(1,{rows[2]})
    assert(s:lookup_stats().evaluated==4098)
    s:clear_lookups()
    assert(s:lookup_stats().retained==0)
end

decisions()
queries()
bounded()
