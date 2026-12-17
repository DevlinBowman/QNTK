-- Follow a single private choice across delegation, nested requests and a
-- divergent replay. Preserve both who received the offer and who decided.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one,two,three=a.ref(1),a.ref(2),a.ref(3)
local function pick(name,question)
    return D.command(name,"",{a.may("value",question,{a.emit("Picked",a.var("value"))})})
end
local book={entities={{id=1},{id=2},{id=3}},definitions={
    D.fact("Picked","item:id"),D.fact("Seal",""),D.fact("Number","n:int"),
    D.command("Mark","",{},"event",a.publish("Seal")),
    pick("Optional",a.offer("choose",two,a.list(three))),
    D.command("Scalar","",{a.may("n",a.prompt("number",two,0,0),{a.emit("Number",a.var("n"))})}),
    D.command("Forced","",{a.emit("Picked",a.forced(a.offer("only",two,a.list(three))))}),
    D.command("Range","low:int high:int",{
        a.emit("Number",a.forced(a.prompt("range",two,a.arg("low"),a.arg("high")))),
    }),
    D.command("Check","minimum:int available:int",{
        a.require_pool(one,a.arg("minimum"),a.arg("available"),"too few"),
    }),
    D.command("Required","",{a.emit("Picked",a.offer("only",two,a.list(three)))}),
    D.interrupt("Hand","to:ref",{a.transfer(a.arg("to"))}),
    D.interrupt("Pause","",{a.discard(a.prompt("check",one,0,1))}),
    D.interrupt("Wait","",{}),
}}
local base=require("lua.strata").open(arg[1],book)

local function reject(s,actor,offer,value)
    local saved=s:save()
    C.equal("stale decision",s:answer(actor,offer,value)~=nil,false)
    C.unchanged("stale rollback",s,saved)
end

local function handoff(s,from,to,id)
    local start=s:size()
    assert(s:submit(1,"Hand",{to}))
    local found=0
    for i=start+1,s:size() do
        local row=s:entry(i)
        if row.kind=="transfer" then
            C.equal("previous chooser",row.args[1],from)
            C.equal("new chooser",row.args[2],to)
            C.equal("original request",row.reference,id)
            found=found+1
        end
    end
    C.equal("one transfer",found,1)
    C.equal("prior authority",s:pending(from),nil)
    C.equal("same prompt",s:pending(to).id,id)
end

local function optional(name,value,fact)
    local s=base:fork()
    assert(s:submit(1,name,{}))
    local offer=s:pending(2)
    C.equal("optional waiting",offer~=nil,true)
    C.equal("declinable",offer.requirement,"may")
    handoff(s,2,3,offer.id)
    assert(s:submit(3,"Pause",{}))
    s=C.recover(s)
    C.equal("outer hidden",s:pending(3),nil)
    assert(s:answer(1,s:pending(1),0))
    handoff(s,3,2,offer.id)
    s=C.recover(s)
    reject(s,2,offer,value)
    reject(s,3,s:pending(2),value)
    local start=s:size()+1
    for _,answer in ipairs({true,false}) do
        local b=s:fork()
        if answer then assert(b:answer(2,b:pending(2),value)) else assert(b:decline(2,b:pending(2))) end
        local row=b:entry(start)
        C.equal("answer kind",row.kind,answer and "answer" or "decline")
        C.equal("answer owner",row.actor,2)
        C.equal("answer binding",row.parent,offer.id)
        C.equal("answer effect",#b:events(fact),answer and 1 or 0)
        C.recover(b)
    end
end

local function singletons()
    local s=base:fork()
    assert(s:submit(1,"Forced",{}))
    C.equal("forced decision",s:pending(2),nil)
    C.equal("forced identity",C.only(s,"Picked").item,3)
    assert(s:submit(1,"Required",{}))
    local q=assert(s:pending(2))
    local before=s:save()
    C.equal("required",s:decline(2,q)~=nil,false)
    C.unchanged("required rollback",s,before)
    assert(s:answer(2,q,3))
    C.equal("both accepted",#C.recover(s):events("Picked"),2)
end

local function branches()
    local s=base:fork()
    local prefix=assert(s:submit(1,"Mark",{}))
    local stale=assert(s:submit(1,"Mark",{}))
    local b=C.recover(s:replay(2))
    local other=assert(b:submit(1,"Mark",{}))
    C.equal("fresh suffix",other~=stale,true)
    C.equal("prefix survives",b:events("Seal")[1],prefix)
    C.equal("old event invalid",pcall(b.position,b,stale),false)
    C.recover(b)
    assert(s:submit(1,"Required",{}))
    assert(s:submit(1,"Wait",{}))
    assert(s:answer(2,s:pending(2),3))
    local before=s:save()
    local ok,why=pcall(s.replay,s,4)
    C.equal("dependent answer",not ok and tostring(why):find("cannot rebind dependent answer",1,true)~=nil,true)
    C.unchanged("failed omission",s,before)
    C.recover(s)
end

local function ranges()
    local s=base:fork()
    for _,args in ipairs({{1,-1},{-1,1}}) do
        local before=s:save()
        local ok,why=s:submit(1,"Check",args)
        C.equal("invalid threshold",ok,nil)
        C.equal("count diagnostic",why,"invalid choice count")
        C.unchanged("invalid threshold",s,before)
    end
    C.command(s,1,"Check",{0,0})
    assert(s:submit(1,"Range",{-1,1}))
    s=C.recover(s)
    local offer=assert(s:pending(2))
    reject(s,2,offer,2)
    for n=-1,1 do
        local branch=s:fork()
        assert(branch:answer(2,branch:pending(2),n))
        C.equal("explicit range answer",C.only(branch,"Number").n,n)
        C.recover(branch)
    end
end

ranges()
optional("Optional",3,"Picked")
optional("Scalar",0,"Number")
singletons()
branches()
