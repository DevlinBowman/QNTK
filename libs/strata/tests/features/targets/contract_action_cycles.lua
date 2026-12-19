-- A generated action must never answer its own legality question through a
-- helper or reaction. An unused alternative or pending continuation is safe.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local T,a=S.Targets,S.Author
local session=require("lua.strata")
local lib=assert(arg[1])

local function routed(key)
    local action=T.action("Send",{})
    local run=T.execute(action,{apply={
        a.set(a.ref(1),"count",a.add(1,a.get(a.ref(1),"count"))),
        a.guard(a.dispatch("Checks",key),"unavailable"),
    }})
    return D.compose({entities={{id=1}}},run,{fields={{"count","int",0},{"key","int",1}},
        definitions={
            D.query("Ready","","bool",true),
            D.query("Probe","","bool",T.possible(action,"execution")),
            D.command("Switch","",{a.set(a.ref(1),"key",2)}),
        },routes={D.route("Checks",1,"Ready"),D.route("Checks",2,"Probe")}})
end

local function rejected(book,root,path)
    local ok,errors,warnings=session.check(lib,book)
    assert(not ok and #errors==1 and #warnings==0,"recursive book admitted")
    local issue=errors[1]
    assert(issue.code=="compile.recursive_call" and issue.operation==root,issue.message)
    assert(issue.message:find(path,1,true),issue.message)
    local opened,why=pcall(session.open,lib,book)
    assert(not opened and tostring(why):find(path,1,true),tostring(why))
end

rejected(routed(2),"Send.execute","Send.execute -> Probe -> Send.execute")
local safe=session.open(lib,routed(1))
assert(safe:submit(1,"Send",{}) and safe:get(1,"count")==1)

local dynamic=session.open(lib,routed(a.get(a.ref(1),"key")))
assert(dynamic:submit(1,"Send",{}))
assert(dynamic:submit(1,"Switch",{}))
local bytes=dynamic:save()
for _,s in ipairs({dynamic,dynamic:restore(bytes),dynamic:replay()}) do
    local probe=s:probe(1,{{command="Send",args={}}})[1]
    assert(not probe.ok and probe.diagnostic.code=="execution.recursive_call")
    assert(probe.diagnostic.outcome=="probe" and s:save()==bytes)
    local ok,why=s:submit(1,"Send",{})
    assert(not ok and why:find("Send.execute -> Probe -> Send.execute",1,true),why)
    local report=s:diagnostic()
    assert(report.code==probe.diagnostic.code and report.outcome=="rolled_back")
    assert(report.operation=="Send.execute" and report.constraint=="Probe")
    assert(s:save()==bytes and s:get(1,"count")==1)
end

local act=T.action("Try",{})
local run=T.execute(act,{apply={a.emit("Sent")}})
local function reaction(step)
    return D.compose({entities={{id=1}}},run,{definitions={
        D.fact("Sent",""),D.procedure("Later","",{a.discard(T.possible(act,"execution"))}),
    },rules={D.rule("after","OnSent","Sent",{step})}})
end
rejected(reaction(a.invoke("Later")),"Try.execute","Try.execute -> Sent -> OnSent -> Later -> Try.execute")
local deferred=session.open(lib,reaction(a.queue(a.actor(),"Later")))
assert(deferred:submit(1,"Try",{}))

-- A restored caller is still active. A rejected answer retains the original
-- decision, so the same player can choose the terminating alternative.
local choose=T.action("Choose",{})
local offered=T.execute(choose,{apply={
    a.let("key",a.prompt("route",a.actor(),1,2)),
    a.guard(a.dispatch("Check",a.var("key")),"unavailable"),
}})
local pending=session.open(lib,D.compose({entities={{id=1}}},offered,{
    definitions={D.query("Yes","","bool",true),
        D.query("Again","","bool",T.possible(choose,"execution"))},
    routes={D.route("Check",1,"Yes"),D.route("Check",2,"Again")},
}))
assert(pending:submit(1,"Choose",{}))
local pause=pending:save()
local resumed=pending:restore(pause)
local question=resumed:pending(1)
assert(not resumed:answer(1,question,2))
local issue=resumed:diagnostic()
assert(issue.code=="execution.recursive_call" and issue.request==question.id)
assert(resumed:save()==pause and resumed:answer(1,question,1))
assert(resumed:replay():save()==resumed:save())

-- The very same listener can defer its work, or resolve it immediately.
-- In the second case the active rule belongs in the failure path.
local resolve=T.action("Resolve",{})
local now=T.execute(resolve,{apply={a.emit("Signal")}})
local function resolving(mode)
    return D.compose({entities={{id=1}},history={mode=mode}},now,{
        definitions={D.fact("Signal",""),
            D.procedure("Work","",{a.discard(T.possible(resolve,"execution"))})},
        rules={D.rule("after","Respond","Signal",{a.queue(a.actor(),"Work"),a.resolve()})},
    })
end
for _,mode in ipairs({"inspection","replay","gameplay"}) do
    local s=session.open(lib,resolving(mode))
    local before=s:save()
    local ok,why=s:submit(1,"Resolve",{})
    assert(not ok and why:find("Resolve.execute -> Signal -> Respond -> Work -> Resolve.execute",1,true),why)
    assert(s:diagnostic().code=="execution.recursive_call" and s:save()==before)
end
