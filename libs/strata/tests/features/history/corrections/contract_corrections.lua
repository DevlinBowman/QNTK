-- A correction may cross independent actions only. Vary a single permission
-- or downstream effect at a time and verify the live and reconstructed journals.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local C=require("tests.contracts.check")
local left,right=a.ref(1),a.ref(2)
local first=a.eq(a.get(left,"x"),1)
local scope=S.Takeback.scope("Edits",{
    commands={"Shift","Rotate","Follow","Touch","Arrange"},
    changes={{subject=left,fields={"x","y"},orders={"cards"}},{subject=right,fields={"z"}}},
    facts={"Seen"},
})
local function axis(field,command)
    local delta=a.arg("delta")
    return D.command(command,"delta:int",{
        scope:inverse(command,{"delta"}),
        a.set(left,field,a.add(a.get(left,field),delta)),
    })
end
local function when(n,steps) return a.when(a.eq(a.arg("mode"),n),steps) end
local seen=a.emit("Seen")
local game=S.compose({
    entities={{id=1},{id=2}},
    fields={{"x","int",0},{"y","int",0},{"z","int",0},{"cards","list",0}},
    definitions={
        D.fact("Seen",""),D.fact("Private",""),
        D.procedure("Helper","",{a.batch({a.set(right,"z",2),a.set(left,"y",2)})}),
        D.command("Load","",{a.set(left,"cards",a.list(left,right))}),
        D.command("Prepare","",{a.queue(left,"Helper")}),
        axis("x","Shift"),axis("y","Rotate"),
        D.command("Follow","mode:int",{
            when(1,{a.when(first,{seen})}),
            when(2,{a.when(a.negate(first),{seen})}),
            when(3,{a.when(first,{seen}),a.when(a.negate(first),{a.set(left,"y",2)})}),
            when(4,{a.set(left,"x",3)}),
            when(5,{a.when(a.negate(first),{a.emit("Private")})}),
            when(6,{a.invoke("Helper")}),
        }),
        D.command("Touch","mode:int",{
            when(1,{a.set(right,"x",2)}),when(2,{a.set(left,"z",2)}),
            when(3,{a.emit("Private")}),when(4,{a.set(right,"cards",a.empty())}),
        }),
        D.command("Arrange","",{a.set(left,"cards",a.list(left))}),
        D.command("Undo","",{scope:undo("Shift")}),
        D.command("UndoTurn","",{scope:undo("Rotate")}),
    },
},scope)
local base=require("lua.strata").open(arg[1],game)
local function shifted(s)
    assert(s:submit(1,"Shift",{1}))
    return s
end
local function blocked(s,label)
    s=C.recover(s)
    local before=s:save()
    local ok,reason=s:submit(1,"Undo",{})
    C.equal(label,ok,nil)
    C.equal("correction refusal",reason,"outside takeback scope")
    C.unchanged("denied correction",s,before)
    C.command(s,1,"Undo",{},"outside takeback scope")
    C.recover(s)
end
for mode=1,6 do
    local s=shifted(base:fork())
    assert(s:submit(1,"Follow",{mode}))
    if mode<6 then blocked(s,"surviving effects "..mode)
    else
        C.command(s,1,"Undo",{})
        C.equal("undo original",s:get(1,"x"),0)
        C.equal("keep nested batch",s:get(2,"z"),2)
        C.equal("keep second axis",s:get(1,"y"),2)
        C.recover(s)
    end
end
for mode=1,4 do
    local s=shifted(base:fork())
    assert(s:submit(1,"Touch",{mode}))
    blocked(s,"permission "..mode)
end
for _,setup in ipairs({"Prepare","Load"}) do
    local s=base:fork()
    assert(s:submit(1,setup,{}))
    shifted(s)
    if setup=="Load" then assert(s:submit(1,"Arrange",{})) end
    blocked(s,"open barrier "..setup)
end
local s=shifted(base:fork())
assert(s:submit(1,"Rotate",{1}))
C.command(s,1,"UndoTurn",{})
s=C.recover(s)
C.command(s,1,"Undo",{})
C.equal("cross earlier correction",s:get(1,"x"),0)
C.equal("retain correction",s:get(1,"y"),0)
C.recover(s)
local other=shifted(base:fork())
assert(other:submit(2,"Rotate",{1}))
blocked(other,"other actor")
local reverse=other:probe(1,{{command="Shift",args={-1}}})[1]
C.equal("ordinary reverse",reverse.takeback,nil)
C.command(other,1,"Shift",{-1})
C.equal("reverse without erasure",other:entry(other:size()).kind,"finish")
C.recover(other)
