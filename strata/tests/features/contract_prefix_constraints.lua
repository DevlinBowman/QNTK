-- Exercise the raw relationship field path with the same capacity and
-- permutation checks used by owned zones. Invalid splits must be atomic.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one=a.ref(1)
local function list(name,field)
    return {name=name,field=field,entered=name.."In",left=name.."Out",capacity=2,
        owner="Player",accepts="Piece"}
end
local source,target=list("Source","pool"),list("Target","bin")
local order=a.list(a.arg("x"),a.arg("y"))
local function invalid(key,value,reason)
    local other=list("Alternate","next")
    other[key]=value
    local ok,why=pcall(S.Zone.reorderPrefix,source,one,order,{destination=other,count=1})
    assert(not ok and why:find(reason,1,true),tostring(why))
end
invalid("grid",true,"without grid placement")
invalid("accepts","Token","matching owner and member")
invalid("field","pool","distinct zones")
local split=S.Zone.reorderPrefix(source,one,order,{
    destination=target,count=a.arg("n"),invalidCount="amount",duplicate="duplicate",invalidOrder="stale",
})
local function field(name) return S.Zone.field(name,{exclusive="place"}) end
local s=require("lua.strata").open(arg[1],{
    entities={{id=1},{id=2},{id=3},{id=4}},fields={field("pool"),field("bin")},
    definitions={
        D.command("Fill","",{a.set(one,"pool",a.list(a.ref(2),a.ref(3),a.ref(4)))}),
        D.command("Split","x:ref y:ref n:int",{split}),
        D.command("Mix","",{S.Zone.shuffle(source,one)}),
    },
})
C.command(s,1,"Fill",{})
C.command(s,1,"Split",{2,2,3},"amount")
C.command(s,1,"Split",{2,2,1},"duplicate")
C.command(s,1,"Split",{3,4,2},"stale")
C.command(s,1,"Split",{3,2,1})
C.command(s,1,"Mix",{})
s=C.recover(s)
local remaining=s:items(s:get(1,"pool"))
table.sort(remaining)
C.list("only suffix and retained prefix",remaining,{2,4})
C.list("transferred exactly once",s:items(s:get(1,"bin")),{3})
