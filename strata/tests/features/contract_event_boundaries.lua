-- One operation has distinct queue, invocation, recall and completion
-- events. Only the documented evidence may cross each read boundary.
local a=require("lua.author")
local C=require("tests.contracts.check")
local D=require("lua.standard.definition")
local e=a.arg("e")
local function query(name,kind,body) return D.query(name,"e:event",kind,body) end
local defs={
    D.procedure("Job","n:int",{a.emit("Done",a.arg("n"))}),
    D.fact("Done","n:int"),D.fact("Observed",""),
    D.command("Children","e:event",{
        a.results("Post","child",e,a.cursor(),{a.guard(false,"spurious child")}),
    }),
    D.command("Post","",{},"event",a.enqueue(a.actor(),"Job",23)),
    D.command("Link","",{a.link(a.actor())}),
    D.query("Changed","","list",a.changed("value",a.opening())),
    D.command("Write","",{a.set(a.actor(),"value",1)}),
    D.command("Redundant","",{a.set(a.actor(),"value",1),a.guard(false,"retry")}),
    D.command("Together","",{a.discard(a.enqueue(a.actor(),"Job",9)),a.resolve()}),
    D.query("Related","e:event root:event","bool",a.caused_by(e,a.arg("root"))),
    D.command("Run","",{a.resolve()}),
    D.command("Repeat","e:event",{a.again("Job",e)}),
    D.command("Recall","e:event",{a.discard(a.event_arg("Job",e,"n"))}),
    query("Owner","ref",a.linked_source(e)),
    query("Member","event",a.group_member(e,1)),
    query("Root","event",a.action_of(e)),
    query("Removed","event",a.removed_work(e)),
    query("JobEvent","bool",a.is_event("Job",e)),
    query("Argument","int",a.event_arg("Job",e,"n")),
    query("JobAncestor","event",a.ancestor("Job",e)),
    query("FactAncestor","event",a.ancestor("Done",e)),
    query("Published","event_list",a.outcomes("Done",e)),
    D.query("Nth","n:int","event",a.history("Job",a.arg("n"))),
}
local game={entities={{id=1}},fields={{"value","int",0}},definitions=defs,rules={
    D.rule("after","Hear","Done",{a.emit("Observed")}),
}}
local s=require("lua.strata").open(arg[1],game)
local function rejects(name,id,reason)
    local before=s:save()
    local read=name=="Published" and s.query_items or s.query
    local ok,why=pcall(read,s,1,name,{id})
    C.equal(name.." refusal",ok,false)
    assert(why:find(reason,1,true),why)
    C.unchanged("failed evidence isolation",s,before)
end
C.command(s,1,"Write",{})
C.command(s,1,"Redundant",{},"retry")
C.list("earlier change retained",s:query_items(1,"Changed",{}),{1})
C.equal("absent action",s:query(1,"Root",{0}),0)
rejects("Member",0,"unknown position")
rejects("Published",0,"expected a completed action")
C.fault(s,1,"Link",{},"expected unbound pending work")
local work=assert(s:submit(1,"Post",{}))
C.command(s,1,"Children",{s:events("Post")[1]})
rejects("Owner",work,"expected linked work")
rejects("Removed",work,"expected a work removal")
C.command(s,1,"Link",{})
C.equal("bound source",s:query(1,"Owner",{work}),1)
C.fault(s,1,"Link",{},"expected unbound pending work")
C.command(s,1,"Run",{})
s=C.recover(s)
local info=s:work_state(work)
local done=s:events("Done")[1]
local observed=s:events("Observed")[1]
local finish=s:events("Job")[1]
local begin=s:event(s:entry(s:position(finish)).parent)
C.equal("bound event",s:query(1,"Removed",{info.transition}),work)
C.equal("direct ancestor",s:query(1,"JobAncestor",{done}),begin)
C.equal("fact ancestor",s:query(1,"FactAncestor",{observed}),done)
C.equal("skip matching finish",s:query(1,"JobAncestor",{info.completion}),begin)
rejects("Owner",work,"expected linked work")
rejects("Removed",info.completion,"expected a work removal")
rejects("Published",begin,"expected a completed action")
rejects("Published",finish,"expected an action scope")
for _,id in ipairs({work,begin,finish,info.transition}) do
    C.equal("only finish counts",s:query(1,"JobEvent",{id}),id==finish and 1 or 0)
    if id==begin or id==finish then C.equal("recorded argument",s:query(1,"Argument",{id}),23)
    else rejects("Argument",id,"wrong evidence") end
    if id~=finish then C.fault(s,1,"Repeat",{id},"wrong completion") end
end
C.command(s,1,"Recall",{finish})
C.command(s,1,"Repeat",{finish})
C.equal("prior occurrence",s:query(1,"Nth",{2}),finish)
for _,n in ipairs({0,3,2147483647}) do C.equal("missing occurrence",s:query(1,"Nth",{n}),0) end
C.command(s,1,"Together",{})
local all=s:events("Done")
local latest=all[#all]
C.equal("diamond ancestry",s:query(1,"Related",{latest,observed}),0)
C.equal("common ancestor",s:query(1,"Related",{latest,s:events("Together")[1]}),1)
C.recover(s)
