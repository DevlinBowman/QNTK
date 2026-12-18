-- Retiring individual payloads must preserve reductions, queued work
-- identity and the prefix visible to a fork made before settlement.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local function catalog(mode)
    return {
        entities={{id=1}},
        history={mode=mode,periods={turn={begins="Start",ends="Close"}},retain={Paid="turn"}},
        definitions={
            D.fact("Paid","n:int"),D.fact("Start",""),D.fact("Close",""),
            D.command("Begin","",{a.emit("Start")}),
            D.command("Post","n:int",{a.emit("Paid",a.arg("n"))},"event",a.enqueue(a.actor(),"Later")),
            D.command("End","reject:bool",{a.emit("Close"),a.guard(a.negate(a.arg("reject")),"late refusal")}),
            D.command("Cut","",{
                a.emit("Close"),a.emit("Paid",3),a.discard(a.prompt("continue",a.actor(),1,2)),
            }),
            D.command("Run","",{a.resolve()}),D.procedure("Later","",{}),
            S.History.query("N","",{event="Paid",reduce="count"}),
            S.History.query("Net","",{event="Paid",reduce="sum",value=function(row) return row:field("n") end}),
        },
    }
end
local function refused(mode,key)
    local book=catalog(mode)
    book.history.limits={[key]="turn"}
    local ok,errors=engine.check(arg[1],book)
    C.equal("conflicting period",ok,false)
    assert(errors[1].message:find("cannot expire",1,true),errors[1].message)
end
refused("inspection","Paid")
refused("gameplay","Start")
refused("replay","Run")
local function verify(s,n,sum,rows)
    C.equal("published count",s:query(1,"N",{}),n)
    C.equal("net sum",s:query(1,"Net",{}),sum)
    C.equal("retained detail",#s:events("Paid"),rows)
end
for _,mode in ipairs({"replay","gameplay"}) do
    local s=engine.open(arg[1],catalog(mode))
    assert(s:submit(1,"Begin",{}))
    local first=assert(s:submit(1,"Post",{7}))
    local sibling=s:fork()
    local before=s:save()
    local ok,why=s:submit(1,"End",{1})
    assert(not ok and why=="late refusal",why)
    C.unchanged("aborted close",s,before)
    verify(s,1,7,1)
    assert(s:submit(1,"End",{0}))
    verify(s,1,7,0)
    verify(sibling,1,7,1)
    assert(sibling:submit(1,"Cut",{}))
    verify(sibling,2,10,2)
    local paused=sibling:restore(sibling:save())
    assert(paused:answer(1,paused:pending(1),1))
    verify(paused,2,10,1)
    s=s:restore(s:save())
    verify(s,1,7,0)
    C.equal("remapped work",s:work(first).name,"Later")
    assert(s:submit(1,"Run",{}))
    assert(s:submit(1,"Begin",{}))
    assert(s:submit(1,"Post",{-2}))
    verify(s,2,5,1)
    assert(s:submit(1,"End",{0}))
    verify(s,2,5,0)
    if mode=="replay" then C.recover(s) end
end
