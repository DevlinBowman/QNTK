-- Expiry removes detail while preserving handles that escaped into
-- fields. A cursor following transient work must retain its own order.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local one=a.ref(1)
local function open(addressed)
    local emit=addressed and a.set(one,"saved",a.publish("Item",7)) or
        a.when(true,{a.emit("Item",7),a.set(one,"saved",a.cursor())})
    local policy={mode="replay",periods={turn={begins="Start",ends="Stop"}},limits={Item="turn"}}
    return engine.open(arg[1],{
        history=policy,entities={{id=1}},fields={{"saved","event",0}},
        definitions={
            D.fact("Start",""),D.fact("Stop",""),D.fact("Item","amount:int"),
            D.command("Open","",{a.emit("Start"),a.undertake({emit})}),
            D.command("Close","",{a.emit("Stop")}),
        },
    })
end
for _,addressed in ipairs({true,false}) do
    local s=open(addressed)
    assert(s:submit(1,"Open",{}))
    local id=s:get(1,"saved")
    C.equal("before close",s:entry(s:position(id)).kind,"fact")
    C.equal("active packet",#s:packet_path(id),1)
    assert(s:submit(1,"Close",{}))
    C.equal("payload gone",#s:events("Item"),0)
    C.equal("same id",s:get(1,"saved"),id)
    C.equal("identity only",s:entry(s:position(id)).kind,"identity")
    for _,host in ipairs({s,C.recover(s),s:replay()}) do
        local path,why=host:packet_path(id)
        C.equal("retired membership",#path,0)
        C.equal("retired evidence",why,"expired")
    end
end
local total=S.History.query("Count","",{event="Transient",reduce="count"})
local game={
    history={mode="replay"},entities={{id=1}},fields={{"cursor","event",0}},
    definitions={
        D.fact("Transient",""),D.fact("Addressed",""),
        D.command("Open","",{
            a.emit("Transient"),a.set(one,"cursor",a.cursor()),
            a.discard(a.publish("Addressed")),
        }),total,
    },
}
local s=engine.open(arg[1],game)
C.equal("transient",s:retention().Transient.transient,true)
assert(s:submit(1,"Open",{}))
C.equal("transient total",s:query(1,"Count",{}),1)
local cursor=s:get(1,"cursor")
C.equal("cursor identity",s:entry(s:position(cursor)).kind,"identity")
C.recover(s)
