-- Play from an endpoint without constructing a wire message. The same named
-- contract must drive host reads, route probes, previews and committed results.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local Player=require("lua.player")
local bind=require("lua.viewer")
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local book={entities={{id=1},{id=2}},fields={{"points","int",0},{"hidden","int",7}},
    expose={points="*"},definitions={
        D.query("Team","captain:ref","list",a.list(a.arg("captain"),two)),
        D.query("Eligible","cost:int free:bool","bool",a.lt(a.arg("cost"),10)),
        D.command("Buy","free:bool cost:int",{
            a.set(one,"points",a.arg("cost")),a.emit("Paid",a.arg("free"),a.arg("cost")),
        }),
        D.fact("Paid","free:bool cost:int"),
        D.command("Choose","",{a.may("n",a.prompt("amount",one,0,3),{a.set(one,"points",a.var("n"))})}),
        D.command("Large","",{a.set(one,"points",a.prompt("large",one,0,1000000))}),
        D.command("Select","",{a.emit("Selected",a.offer("target",one,a.list(two,one)))}),
        D.fact("Selected","target:id"),
    }}
local s=S.open(arg[1],book)
local cart={cost=5,free=false}
local candidate={command="Buy",args=cart}
local check={query="Eligible",args=cart}
local saved=s:save()
for _,branch in ipairs({s,s:fork(),s:restore(saved),s:replay()}) do
    C.list("list inference",branch:query(1,"Team",{captain=1}),{1,2})
    C.list("numeric compatibility",branch:query_items(1,"Team",{1}),{1,2})
    assert(branch:viability(1,{candidate,check})[1] and branch:probe(1,{candidate,check})[2].ok)
    C.rejects("missing Buy argument cost",branch.submit,branch,1,"Buy",{free=false})
    C.rejects("unexpected Buy argument extra",branch.probe,branch,1,{{command="Buy",args={extra=9}}})
    assert(not pcall(branch.submit,branch,1,"Buy",{1,cost=5}))
    C.unchanged("nonmutating checks",branch,saved)
end

local fields={{entity=1,field="points"},{entity=1,field="hidden"},{query="Team",args={captain=1}}}
local endpoint=bind(s,1,{fields=fields,preview=fields,disclosure="legal",
    candidates={{command="Buy",expand=function() return {candidate} end},"Choose","Large","Select"}})
local function read() return assert(Player.read(endpoint)) end
local start,stale=read(),read()
assert(start.state.view.hidden==nil and type(start.state.view.Team[1])=="string")
local child=assert(start:choices(start.rows[1])).routes[1]
assert(start:preview(child).view.points==5 and s:save()==saved)
local receipt=assert(start:submit(child))
assert(start:submit(child).id==receipt.id and s:revision()==1)
assert(not stale:submit(child))
local paid=s:latest("Paid")
assert(paid.inputs.free==0 and paid.inputs.cost==5 and cart.free==false)
local page=read()
assert(page:submit(page.rows[2]))
local question=read()
assert(question.rows[1].value==0 and question.rows[5].decline)
assert(question:preview(question.rows[1]).view.points==0)
assert(question:submit(question.rows[5]) and s:get(1,"points")==5)
page=read()
assert(page:submit(page.rows[3]))
local large=read()
assert(large.range.max==1000000 and #large.rows==0)
assert(not large:submit{value=-1})
assert(large:submit{value=123456} and s:get(1,"points")==123456)
page=read()
assert(page:submit(page.rows[4]))
local pick=read()
local chosen=pick.rows[1]
assert(type(chosen.value)=="string" and not pick:submit{value=2})
assert(pick:submit(chosen) and s:latest("Selected").inputs.target==2)
assert(s:replay():save()==s:save())
local private=bind(s,1,{candidates={candidate}})
local offered=Player.read(private)
assert(not offered:preview(offered.rows[1]))
assert(not Player.read(function() return nil,"offline" end))
