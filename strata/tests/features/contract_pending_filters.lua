-- Source identity, category, and current controller constrain one pending
-- occurrence together. Unspecified dimensions are wildcards in both APIs.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local Q,T=S.Selection,S.Targets
local define=S.Symbols.define
local job=define("Concept","Parcel",{identity="event"})
local domain=S.Pending.domain(job,{binding="Filed",source="sender",group="category",
    groupOf=define("Query","ParcelClass"),filters={"size"}})
local jobs=domain:selector("Jobs",{controller="self"})
local groups={category=function(name) if name=="urgent" then return 2 end end}
local function plan(category,size)
    return T.define{targets={T.bind("job",jobs,{category=category,size=size})},groups=groups}
end
local urgent=plan("urgent",3)
local person=define("Concept","Sender")
local senders=define("Selector","Senders",{result=person,query=define("Query","AllSenders")})
local sender=T.bind("sender",senders)
local restricted=T.define{
    targets={sender,T.bind("job",jobs,{source=sender,size=3})},
    accepts=function(selector,_,item)
        if selector==jobs then return a.eq(a.invoke("ParcelClass",item),2) end
        return true
    end,
}
local inputs=restricted.inputs
local function invalid(field,...)
    local ok,why=pcall(plan,...)
    assert(not ok and why:find("invalid pending "..field,1,true),why)
end
invalid("category","missing",1)
invalid("size","urgent",0.5)
local graph=S.Symbols.catalog()
local action=define("Action","Inspect")
local scope=graph:scope(action)
local function query(name,args)
    local pool=scope:lower(Q.candidates(jobs,args),name)
    return D.query(name,"","event_list",pool)
end
local work=a.var("work")
local game=graph:compile({entities={{id=1},{id=2}},definitions={
    D.fact("Filed","work:event sender:id category:int size:int"),
    D.command("Send","sender:ref class:int size:int",{
        a.let("work",a.enqueue(a.actor(),"Task")),
        a.emit("Filed",work,a.id(a.arg("sender")),a.arg("class"),a.arg("size")),
    },"event",work),
    D.procedure("Task","",{}),
    D.command("Transfer","item:event",{a.handoff_at(a.arg("item"),a.ref(2))}),
    D.query("Available","","bool",urgent:available{controller=a.actor()}),
    D.query("AllSenders","","list",a.entities()),
    D.query("EligibleSenders","","list",restricted:pool(inputs[1],{controller=a.actor()},nil,nil,true)),
    D.query("EligibleJobs","sender:ref","event_list",restricted:pool(inputs[2],{controller=a.actor()})),
    D.query("AcceptJob","sender:ref job:event","bool",
        restricted:matches(inputs[2],{controller=a.actor()},a.arg("job"))),
    query("Sent",{source=a.ref(1)}),
    query("Large",{source=a.ref(1),size=3}),
    query("Urgent",{category=2,size=3}),
}}, {chooser=a.actor(),order="oldest",public=true})
local s=require("lua.strata").open(arg[1],game)
local function send(owner,source,category,size)
    return assert(s:submit(owner,"Send",{source,category,size}))
end
local first=send(1,1,1,3)
local second=send(1,1,2,1)
local third=send(1,2,2,3)
local fourth=send(2,1,2,3)
local function verify(actor,sent,large,eligible)
    local before=s:save()
    C.list("sender",s:query_items(actor,"Sent",{}),sent)
    C.list("sender and size",s:query_items(actor,"Large",{}),large)
    C.list("both filters",s:query_items(actor,"Urgent",{}),eligible)
    C.equal("bound eligibility",s:query(actor,"Available",{}),#eligible>0 and 1 or 0)
    C.unchanged("pending reads",s,before)
end
C.list("refined sources",s:query_items(1,"EligibleSenders",{}),{2})
C.list("only wrong category or size",s:query_items(1,"EligibleJobs",{1}),{})
C.equal("rejected pair",s:query(1,"AcceptJob",{1,first}),0)
C.equal("accepted pair",s:query(1,"AcceptJob",{2,third}),1)
C.equal("external category",s:query(1,"ParcelClass",{second}),2)
verify(1,{first,second},{first},{third})
verify(2,{fourth},{fourth},{fourth})
C.command(s,1,"Transfer",{third})
s=C.recover(s)
C.list("lost authority",s:query_items(1,"EligibleSenders",{}),{})
C.list("new controller",s:query_items(2,"EligibleSenders",{}),{1,2})
verify(1,{first,second},{first},{})
verify(2,{fourth},{fourth},{third,fourth})
