-- Event order can oppose journal order. Project composite keys and matching
-- buckets through the public authoring operations, including invalid lookups.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local entry,head=a.var("entry"),a.arg("head")
local function index(key,order)
    return a.index_events(key,a.work_items(order),"entry",{
        a.pending_at(entry,"Item","n"),a.owner_at(entry),
    })
end
local first=index("first","newest")
local last=index("last","oldest")
local function query(name,result,expression)
    return {kind="query",name=name,params="head:event",result=result,
        body={first,last,a.finish(expression)}}
end
local book={entities={{id=1},{id=2}},definitions={
    D.procedure("Item","n:int",{}),
    D.command("Push","n:int",{},"event",a.enqueue(a.actor(),"Item",a.arg("n"))),
    D.command("Drop","head:event",{a.cancel_at(head)}),
    query("Heads","event_list",a.group_heads("first")),
    query("Number","int",a.group_key("first",head,1)),
    query("Seat","ref",a.group_key("first",head,2)),
    query("Same","event_list",a.group_members("first",head,"first")),
    query("Other","event_list",a.group_members("first",head,"last")),
    query("Equal","bool",a.eq(a.group_heads("first"),a.group_heads("last"))),
}}
local s=engine.open(arg[1],book)
local function read(name,id) return s:query_items(1,name,{id or 0}) end
C.list("empty index",read("Heads"),{})
for _,name in ipairs({"Same","Other"}) do
    local ok,why=pcall(read,name,0)
    C.equal("empty representative",ok,false)
    assert(why:find("expected group representative",1,true),why)
end
C.equal("empty equality",s:query(1,"Equal",{0}),1)
local function push(who,n) return assert(s:submit(who,"Push",{n})) end
local i=push(1,-5)
local j=push(2,-5)
local k=push(1,2147483647)
local l=push(1,-5)
local m=push(1,2147483647)
s=C.recover(s)
local before=s:save()
C.list("first in input order",read("Heads"),{m,l,j})
C.equal("ordered event equality",s:query(1,"Equal",{0}),0)
C.list("own bucket",read("Same",l),{l,i})
C.list("matched bucket",read("Other",m),{k,m})
C.list("same price other seat",read("Other",j),{j})
C.equal("signed key",s:query(1,"Number",{l}),-5)
C.equal("typed key",s:query(1,"Seat",{j}),2)
for _,id in ipairs({0,i,k}) do
    local ok,why=pcall(read,"Same",id)
    C.equal("nonrepresentative",ok,false)
    assert(why:find("expected group representative",1,true),why)
end
C.unchanged("temporary indexes",s,before)
C.command(s,1,"Drop",{l})
C.list("promote next head",read("Heads"),{m,j,i})
C.recover(s)

local function invalid(reason,...)
    local steps={...}
    local spec={entities={{id=1}},definitions={
        book.definitions[1],D.command("Bad","head:event",steps),
    }}
    local ok,why=pcall(engine.open,arg[1],spec)
    C.equal("invalid index",ok,false)
    assert(why:find(reason,1,true),why)
end
invalid("expected event collection",a.index_events("a",a.empty(),"entry",{1}))
invalid("empty outcome key",a.index_events("a",a.work_items(),"entry",{}))
for _,value in ipairs({a.empty(),a.work_items()}) do
    invalid("expected scalar outcome key",a.index_events("a",a.work_items(),"entry",{value}))
end
invalid("duplicate local",first,first)
invalid("use an event index projection",first,a.discard(a.var("first")))
invalid("use an event index projection",first,a.assign("first",1))
invalid("unknown event index",a.discard(a.group_heads("absent")))
invalid("unknown event index",a.let("i",1),a.discard(a.group_heads("i")))
for _,column in ipairs({0,3}) do
    invalid("invalid outcome key column",first,a.discard(a.group_key("first",head,column)))
end
invalid("incompatible outcome keys",first,a.index_events("b",a.work_items(),"entry",{1,1}),
    a.discard(a.group_members("first",head,"b")))
