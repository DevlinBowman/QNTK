-- Identical final values can come from the wrong subject or input.
-- Require each surviving effect to retain both coordinates during replay.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local scope=S.Takeback.scope("Local",{
    commands={"Switch","Record","A","B","Notify","Hidden","Conditional"},
    facts={"Note"},changes={{subject=one,fields={"flag","left"}}},
})
local other=S.Takeback.scope("Other",{
    commands={"Foreign"},changes={{subject=one,fields={"hidden"}}},
})
local switched=a.get(one,"flag")
local turn=a.negate(switched)
local function note(condition)
    return {a.when(condition,{a.emit("Note",1)})}
end
local game=S.compose({
    entities={{id=1},{id=2}},
    fields={{"flag","bool",false},{"left","int",0},{"hidden","int",0}},
    definitions={
        D.fact("Note","value:int"),
        D.command("Switch","",{a.set(one,"flag",true)}),
        D.command("A","",note(switched)),D.command("B","",note(turn)),
        D.command("Record","",{
            a.when(switched,{a.set(one,"left",1)}),a.when(turn,{a.set(two,"left",1)}),
        }),
        D.command("Hidden","",{a.set(one,"hidden",1)}),
        D.command("Conditional","",{a.when(turn,{a.discard(a.prompt("decision",one,1,2))})}),
        D.command("Foreign","",{a.set(one,"hidden",1)}),
        D.command("CancelForeign","",{other:undo("Foreign")}),
        D.command("Notify","",{a.discard(a.publication({a.emit("Note",1)}))}),
        D.command("Undo","",{scope:undo("Switch")}),
    },
    rules={D.rule("after","Nested","Notify",{a.emit("Note",2)})},
},scope,other)
local base=require("lua.strata").open(arg[1],game)
C.command(base,1,"Switch",{})
for _,steps in ipairs({{"A","B"},{"Record"},{"Hidden"},{"Conditional"},{"Foreign","CancelForeign"}}) do
    local s=base:fork()
    for _,name in ipairs(steps) do C.command(s,1,name,{}) end
    C.command(s,1,"Undo",{},"outside takeback scope")
    C.recover(s)
end
local s=base:fork()
C.command(s,1,"Notify",{})
C.command(s,1,"Undo",{})
s=C.recover(s)
C.equal("flag restored",s:get(1,"flag"),0)
local events=s:events("Note")
C.equal("nested effects",#events,2)
C.equal("surviving group",s:context(events[1]).count,1)
C.equal("observer effect",s:inputsAt(events[2],"Note").value,2)
