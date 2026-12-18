-- Two retirement clocks divide the journal at different rows. Preserve a
-- cursor on either side of the first cut until its own payload expires.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one=a.ref(1)
local function capture(key,field)
    return a.when(true,{
        a.emit(key),a.let(field,a.cursor()),
        a.guard(a.eq(a.cursor(),a.var(field)),"unstable cursor"),
        a.set(one,field,a.var(field)),
    })
end
local game={
    history={mode="replay",periods={
        short={begins="Open",ends="Tick"},long={begins="Start",ends="Stop"},
    },retain={Child="match"},limits={Brief="short",Lasting="long"}},
    rules={D.rule("after","Follow","Brief",{a.emit("Child")})},
    entities={{id=1}},fields={{"left","event",0},{"right","event",0}},
    definitions={
        D.fact("Start",""),D.fact("Stop",""),D.fact("Open",""),D.fact("Tick",""),
        D.fact("Brief",""),D.fact("Child",""),D.fact("Lasting",""),
        D.command("Post","",{
            a.emit("Start"),a.discard(a.cursor()),a.emit("Open"),
            capture("Lasting","left"),a.emit("Brief"),capture("Lasting","right"),
        }),
        D.command("Cut","",{a.emit("Tick")}),D.command("Finish","",{a.emit("Stop")}),
    },
}
local s=require("lua.strata").open(arg[1],game)
assert(s:submit(1,"Post",{}))
local first,last=s:get(1,"left"),s:get(1,"right")
assert(s:position(first)<s:position(last))
local function check(session,kind)
    for _,id in ipairs({first,last}) do
        C.equal("cursor row",session:entry(session:position(id)).kind,kind)
    end
end
local original=s:fork()
assert(s:submit(1,"Cut",{}))
local child=s:entry(s:position(s:events("Child")[1]))
C.equal("retained parent",s:entry(child.parent).kind,"rule")
C.equal("retired short",#s:events("Brief"),0)
C.equal("still visible",#s:events("Lasting"),2)
check(s,"fact")
s=C.recover(s)
assert(s:submit(1,"Finish",{}))
C.equal("retired long",#s:events("Lasting"),0)
check(C.recover(s),"identity")
check(original,"fact")
C.equal("other fork",#original:events("Brief"),1)
