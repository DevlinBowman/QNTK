-- Even a gameplay-only session needs input history when an admitted
-- command can retract. A transient helper may leave an ordering identity.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local one=a.ref(1)
local scope=S.Takeback.scope("Changes",{commands={"Edit"},facts={"Mark"},
    changes={{subject=one,fields={"n"}}}})
local setup=S.compose({
    entities={{id=1}},fields={{"n","int",0}},
    definitions={
        D.fact("Start",""),D.fact("End",""),D.fact("Mark",""),
        D.query("Helper","","int",1),
        D.command("Edit","",{
            a.emit("Mark"),a.discard(a.invoke("Helper")),a.discard(a.cursor()),a.set(one,"n",1),
        }),
        D.command("Undo","",{scope:undo("Edit")}),
        D.command("Close","",{a.emit("End")}),
    },
},scope)
setup.history={mode="gameplay",periods={turn={begins="Start",ends="End"}},retain={Mark="turn"}}
local s=engine.open(arg[1],setup)
C.equal("unique pages",s:shared_rows(),0)
assert(s:submit(1,"Edit",{}))
C.equal("private edit",s:shared_rows(),0)
C.equal("edited",s:get(1,"n"),1)
C.equal("undo evidence",s:retention().Mark.transient,false)
s=C.recover(s)
assert(s:submit(1,"Undo",{}))
C.equal("correction",s:get(1,"n"),0)
C.recover(s)
setup.history.limits={Mark="turn"}
local partial=engine.open(arg[1],setup)
for _=1,3 do
    assert(partial:submit(1,"Edit",{}))
    assert(partial:submit(1,"Close",{}))
end
local prefix=partial:event(partial:size())
assert(partial:submit(1,"Edit",{}))
assert(partial:submit(1,"Undo",{}))
C.equal("stable prefix",partial:event(partial:position(prefix)),prefix)
C.equal("prior value",partial:get(1,"n"),1)
C.recover(partial)
local closed=engine.open(arg[1],setup)
assert(closed:submit(1,"Edit",{}))
assert(closed:submit(1,"Close",{}))
C.equal("expired detail",#closed:events("Mark"),0)
local saved=closed:save()
assert(not closed:submit(1,"Undo",{}))
C.unchanged("outside scope",closed,saved)
C.recover(closed)

-- Permitting traversal of the closing fact changes the required history.
setup.records.Takeback.Changes.facts.End=true
local function refused()
    local ok,issues=engine.check(arg[1],setup)
    C.equal("insufficient history",ok,false)
    assert(issues[1].message:find("takeback verification",1,true),issues[1].message)
end
refused()
setup.records.Takeback.Changes.facts.End=nil
table.insert(setup.definitions,D.command("Revert","",{a.retract("Edit",a.history("Edit"))}))
refused()
