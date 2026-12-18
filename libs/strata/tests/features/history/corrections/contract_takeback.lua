-- A surviving fact must retain the same ordered contents even when removing
-- an input changes the allocation of list handles during reconstruction.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local C=require("tests.contracts.check")
require("tests.support.takeback")(arg[1])
local player=a.actor()
local scope=S.Takeback.scope("Local",{
    commands={"Shift","Allocate","Tell","Record","Route","Touch"},facts={"Report","A","B"},
    changes={{subject=player,fields={"slot","saved"}}},
})
local slot=a.get(player,"slot")
local first,second=a.ref(1),a.ref(2)
local values=a.var("values")
local list=a.list(first,second,first)
local amount=a.arg("amount")
local book=S.compose({
    fields={{"slot","int",0},{"saved","list",0},{"outside","int",0}},entities={{id=1},{id=2}},
    definitions={
        D.command("Shift","amount:int",{
            scope:inverse("Shift",{"amount"}),a.set(player,"slot",a.add(slot,amount)),
        }),
        D.command("Touch","",{a.set(player,"outside",0)}),
        D.command("Allocate","",{a.discard(list)}),
        D.command("Tell","dependent:bool",{
            a.let("values",a.empty()),
            a.let("reorder",a.both(a.arg("dependent"),a.eq(slot,1))),
            a.when(a.negate(a.var("reorder")),{a.assign("values",list)}),
            a.when(a.var("reorder"),{
                a.assign("values",a.list(first,first,second)),
            }),
            a.emit("Report",player,values,7),
        }),
        D.fact("A",""),D.fact("B",""),
        D.command("Route","",{
            a.when(a.eq(slot,1),{a.emit("A")}),
            a.when(a.eq(slot,0),{a.emit("B")}),
        }),
        D.command("Record","",{a.set(player,"saved",list)}),
        D.fact("Report","owner:ref items:list n:int"),
        D.command("UndoShift","",{scope:undo("Shift")}),
        D.command("UndoAllocate","",{scope:undo("Allocate")}),
    },
},scope)
local engine=require("lua.strata")
local function verify(s,command,allowed,expected)
    s=C.recover(s)
    local before=s:save()
    local preview=s:probe(1,{{command=command}})[1]
    C.equal("list takeback admission",preview.ok,allowed)
    C.unchanged("takeback projection",s,before)
    local ok,why=s:submit(1,command,{})
    C.equal("list takeback execution",ok~=nil,allowed)
    if not allowed then
        C.equal("dependency refusal",why,"outside takeback scope")
        C.unchanged("dependent evidence",s,before)
    else
        C.equal("surviving action",preview.takeback,true)
    end
    s=C.recover(s)
    local fact=C.only(s,"Report")
    C.equal("scalar preserved",fact.n,7)
    C.list("surviving list",s:items(fact.items),expected)
end

local function exercise(base)
    local barrier=base:fork()
    assert(barrier:submit(1,"Shift",{1}) and barrier:submit(1,"Touch",{}))
    assert(barrier:storage().writes==2)
    C.command(C.recover(barrier),1,"UndoShift",{},"outside takeback scope")
    for _,dependent in ipairs({false,true}) do
        local s=base:fork()
        assert(s:submit(1,"Shift",{1}))
        assert(s:submit(1,"Tell",{dependent}))
        verify(s,"UndoShift",not dependent,dependent and {1,1,2} or {1,2,1})
    end
    local s=base:fork()
    assert(s:submit(1,"Allocate",{}))
    assert(s:submit(1,"Record",{}))
    assert(s:submit(1,"Tell",{false}))
    verify(s,"UndoAllocate",true,{1,2,1})
    local route=base:fork()
    assert(route:submit(1,"Shift",{1}) and route:submit(1,"Route",{}))
    C.command(route,1,"UndoShift",{},"outside takeback scope")
    C.only(route,"A")
    C.equal("no substituted signal",#route:events("B"),0)
    C.command(base,1,"UndoShift",{},"outside takeback scope")
    assert(base:submit(1,"Shift",{2}))
    C.equal("inverse available",base:probe(1,{{command="Shift",args={-2}}})[1].takeback,true)
    assert(base:submit(1,"Shift",{-2}))
    C.equal("inverse restores",base:get(1,"slot"),0)
    C.recover(base)
end
exercise(engine.open(arg[1],book))
book.history={mode="replay",collections="published"}
exercise(engine.open(arg[1],book))
