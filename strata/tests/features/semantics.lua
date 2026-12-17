-- Change one rule and verify that public descriptions, prose and actual
-- admission agree without giving tools access to private execution details.
local A=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local P=require("lua.prose")
local S=require("lua.strata")

local function fixture(limit)
    local n=A.arg("count")
    local action=R.action("Deliver",{
        params="actor:ref player:ref count:int",
        requires={
            {"courier",concept="Courier",parameter="player"},
            {"route",relation="CanReach",origin=A.arg("actor"),parameter="player"},
            {"capacity",A.lt(n,limit+1),parameter="count"},
        },
        apply={A.set(A.arg("player"),"taken",n)},
    })
    return D.compose({
        fields={{"taken","int",0}},entities={{id=1},{id=2}},
        definitions={
            R.concept("Person",{where=function() return true end}),
            R.concept("Courier",{extends="Person",where=function(x) return A.eq(x,A.ref(2)) end}),
            R.relation("CanReach",{from="Person",to="Courier",where=function(x) return A.eq(x,A.ref(1)) end}),
            D.query("Private","subject:ref","bool",true),
            D.export(D.procedure("Indirect","actor:ref count:int",{
                A.guard(A.invoke("Private",A.arg("actor")),"internal"),
                A.when(A.eq(A.actor(),A.ref(2)),{A.guard(A.lt(n,2),"conditional")}),
            })),
            D.command("Send","count:int",{A.invoke("Deliver",A.actor(),A.ref(2),n)}),
        },
    },action)
end

local function describe(book)
    local rows={}
    for i,entry in ipairs(C.describe(book)) do
        assert(not entry.inputs and not entry.category and not entry.allowed)
        rows[i]=entry
    end
    local byName={}
    for i,row in ipairs(C.describe(book,{semantics=true})) do
        assert(row.name==rows[i].name and row.params==rows[i].params and row.result==rows[i].result)
        assert(not row.body and not row.source)
        byName[row.name]=row
    end
    return byName
end

local function test(limit)
    local book=fixture(limit)
    local public=describe(book)
    local op=public.Deliver
    assert(op.allowed=="Deliver.allowed" and op.category=="action")
    assert(public.Courier.extends=="Person" and public.CanReach.to=="Courier")
    assert(not public.Private and not public["Deliver.check.capacity"])
    assert(#public.Indirect.inputs[1].concepts==0 and not public.Indirect.inputs[2].maximum)
    local who=op.inputs[2]
    assert(who.name=="player" and who.concepts[1]=="Courier")
    assert(who.relations[1].name=="CanReach" and who.relations[1].origin=="actor")
    assert(op.inputs[3].maximum==limit)
    who.concepts[1]="Other"
    assert(describe(book).Deliver.inputs[2].concepts[1]=="Courier")
    local aliases,env=P.parameters("sender:ref driver:ref")
    aliases.Courier={driver={"the driver"}}
    local r=P.new(book,{aliases=aliases,actions={Deliver={forms={"send {count} via {player} from {actor}"}}}})
    assert(not r:parse("send 3 via sender from sender"))
    local node=assert(r:parse("send 3 via the driver from sender"))
    local call=r:call(node,env)
    assert((call~=nil)==(limit>=3))
    local s=S.open(arg[1],book)
    assert(s:query(1,op.allowed,{1,2,3})==(limit>=3 and 1 or 0))
    assert(s:query(2,op.allowed,{2,2,1})==0)
    assert((s:submit(1,"Send",{3})~=nil)==(limit>=3))
    assert(s:get(2,"taken")==(limit>=3 and 3 or 0))
end

test(2)
test(3)
local book=fixture(2)
table.insert(book.rules,D.rule("before","Clamp","Deliver",{A.amend("count",2)}))
assert(describe(book).Deliver.mayAmend)
local reader=P.new(book,{aliases={ref={sender={"sender"},driver={"driver"}}}})
local node=assert(reader:parse("Deliver actor sender player driver count 3"))
assert(reader:call(node,{sender=A.ref(1),driver=A.ref(2)}))
local s=S.open(arg[1],book)
assert(s:submit(1,"Send",{3}) and s:get(2,"taken")==2)
