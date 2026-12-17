-- Replaying without an input must preserve the meaning of each survivor.
-- Compare omission and retraction under identity reuse, suspension and nesting.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one=a.ref(1)
local scope=S.Takeback.scope("Window",{commands={"Mark","Ask"},changes={{subject=one,fields={"ready"}}}})
local ready=a.get(one,"ready")
local prompt=a.prompt("number",one,0,1)
local function undo(name) return a.retract(name,a.history(name)) end
-- The standard gesture always names the latest command. Supply an older
-- occurrence to the native operation to check enforcement below the helper.
local older=scope:undo("Mark")
older.inputs[1]=a.history("Mark",2)
local defs={
    D.command("Deal","piece:ref",{},"list",a.list(a.arg("piece"))),
    D.command("Keep","cards:list",{a.set(one,"held",a.arg("cards"))}),
    D.command("Older","",{older}),
    D.command("Same","",{a.invoke("Mark"),undo("Mark")}),
    D.command("Forced","",{a.discard(a.forced(a.prompt("single",one,1,1)))}),
    D.command("UndoForced","",{undo("Forced")}),
    D.command("Create","",{},"ref",a.create()),
    D.command("Mark","",{a.set(one,"ready",true)}),
    D.command("Ask","",{a.discard(prompt)}),
    D.command("Nested","",{a.invoke("Mark")}),
    D.command("Changed","create:bool",{
        a.when(a.negate(ready),{
            a.when(a.arg("create"),{a.discard(a.create())}),
            a.when(a.negate(a.arg("create")),{a.discard(prompt)}),
        }),
    }),
    D.command("Never","",{a.discard(prompt),undo("Mark")}),
    D.command("Undo","",{undo("Mark")}),
    D.command("NestedUndo","",{a.invoke("Undo")}),
    D.command("UndoCreate","",{undo("Create")}),
    D.command("UndoAsk","",{undo("Ask")}),
    D.command("Wrong","",{a.retract("Ask",a.history("Mark"))}),
    D.command("ChooseEvent","which:event",{a.retract("Mark",a.arg("which"))}),
    D.command("Scoped","",{scope:undo("Mark")}),
    D.command("ScopedAsk","",{scope:undo("Ask")}),
    D.command("Literal","value:int",{},"int",a.arg("value")),
}
for _,kind in ipairs({"id","ref","optional_ref"}) do
    defs[#defs+1]=D.command("Use_"..kind,"value:"..kind,{})
end
local game=S.compose({entities={{id=1}},fields={{"held","list",0},{"ready","bool",false}},definitions=defs},scope)
local base=require("lua.strata").open(arg[1],game)
for _,bad in ipairs({1.5,-1,"1",false,2^53}) do
    C.rejects("invalid replay revision",base.replay,base,bad)
end
local function refuse(s,name,reason,args)
    local before=s:save()
    local result,why=s:submit(1,name,args or {})
    C.equal("invalid correction "..name,result,nil)
    C.equal("correction reason "..name,why,reason)
    C.unchanged("rejected "..name,s,before)
    C.recover(s)
end

local function identities()
    local start=base:fork()
    local old=assert(start:submit(1,"Create",{}))
    C.command(start,1,"Mark",{})
    local id=assert(start:submit(1,"Create",{}))
    for _,kind in ipairs({"id","ref","optional_ref"}) do
        local s=start:fork()
        C.command(s,1,"Use_"..kind,{old})
        if kind=="optional_ref" then C.command(s,1,"Use_"..kind,{0}) end
        C.recover(s:replay(2))
        C.command(s,1,"Use_"..kind,{id})
        local saved=s:save()
        local ok,why=pcall(s.replay,s,2)
        C.equal("suffix reference "..kind,ok,false)
        assert(why:find("cannot rebind identity",1,true),why)
        C.unchanged("rejected omission",s,saved)
        C.recover(s)
    end
    C.command(start,1,"Literal",{id})
    C.recover(start:replay(2))
end

local function roots()
    local s=base:fork()
    local outside="outside takeback scope"
    refuse(s,"Scoped",outside)
    C.command(s,1,"Nested",{})
    refuse(s,"Scoped",outside)
    refuse(s,"Undo","cannot retract nested or resumed command")
    C.command(s,1,"Mark",{})
    refuse(s,"NestedUndo","retraction requires fresh input")
    -- The two latest marks have identical effects. Only recency rules
    -- out the older one, with no nesting or changed survivor to mask it.
    local repeated=base:fork()
    for i=1,3 do C.command(repeated,1,"Mark",{}) end
    refuse(repeated,"Older",outside)
    C.command(repeated,1,"Scoped",{})
    C.recover(repeated)
    refuse(s,"Same","expected prior command")
    refuse(s,"Wrong","expected prior command")
    refuse(s,"ChooseEvent","expected prior command",{s:event(1)})
    assert(s:submit(1,"Ask",{}))
    s=C.recover(s)
    assert(s:answer(1,s:pending(1),0))
    refuse(s,"UndoAsk","cannot retract nested or resumed command")
    refuse(s,"ScopedAsk",outside)
    refuse(s,"Undo","cannot retract across identity or choice")
    assert(s:submit(1,"Never",{}))
    local saved=s:save()
    local ok,why=s:answer(1,s:pending(1),0)
    C.equal("resumed inverse",ok,nil)
    C.equal("fresh input",why,"retraction requires fresh input")
    C.unchanged("still waiting",s,saved)
    C.recover(s)
end

local function forced()
    local s=base:fork()
    C.command(s,1,"Forced",{})
    C.equal("settled singleton",s:pending(1),nil)
    local saved=s:save()
    C.equal("choice preview",s:probe(1,{{command="UndoForced",args={}}})[1].ok,false)
    C.unchanged("preview singleton",s,saved)
    refuse(s,"UndoForced","cannot retract across identity or choice")
end

local function divergence()
    for flag=0,1 do
        local s=base:fork()
        C.command(s,1,"Mark",{})
        C.command(s,1,"Changed",{flag})
        refuse(s,"Undo","incompatible replay")
    end
    local s=base:fork()
    C.command(s,1,"Create",{})
    local saved=s:save()
    C.equal("creation preview",s:probe(1,{{command="UndoCreate",args={}}})[1].ok,false)
    C.unchanged("preview identity",s,saved)
    refuse(s,"UndoCreate","cannot retract across identity or choice")
    C.command(s,1,"Mark",{})
    local branch=C.recover(s:replay(1))
    C.command(branch,1,"Undo",{})
    C.equal("reserved undo",branch:get(1,"ready"),0)
    C.recover(branch)
end

-- The second Deal inherits the omitted Deal's numeric slot. That never
-- authorizes rebinding an input to different ordered contents.
local function collections()
    local s=base:fork()
    local other=assert(s:submit(1,"Create",{}))
    local prefix=assert(s:submit(1,"Deal",{1}))
    local omitted=assert(s:submit(1,"Deal",{other}))
    local survivor=assert(s:submit(1,"Deal",{1}))
    C.command(s,1,"Keep",{prefix})
    local branch=C.recover(s:replay(3))
    C.list("prefix survives",branch:items(branch:get(1,"held")),{1})
    C.list("slot was reused",branch:items(omitted),{1})
    C.list("old slot differs",s:items(omitted),{other})
    C.command(s,1,"Keep",{omitted})
    local saved=s:save()
    local ok,why=pcall(s.replay,s,3)
    C.equal("collection rebind",ok,false)
    assert(tostring(why):find("cannot rebind collection",1,true),tostring(why))
    C.unchanged("refused omission",s,saved)
    C.list("original survives",s:items(s:get(1,"held")),{other})
    C.list("later survivor",s:items(survivor),{1})
    C.recover(s)
end

collections()
identities()
roots()
forced()
divergence()
