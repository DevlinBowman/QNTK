-- Check containing calls, rule boundaries and the direct-results index
-- independently of the packet used to group an inline application.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local graph=S.Symbols.catalog()
local task=S.Symbols.define("Operation","Task")
local fact=S.Symbols.define("Fact","Changed")
local Step=S.Action "Step" {}
local Job=S.Concept "Job" {steps=S.Parameter.many(Step.check)}
local function compose(name,build)
    local action=Step:define(name){build=build}
    local owner=Job(name){steps={action{}}}
    local parts=Step:compose(owner,"steps",{},graph:scope(owner))
    return owner,parts[1]
end

local function call() return a.invoke(task) end
local inner,group=compose("Pair",function()
    return {a.let("n",1),call(),call(),a.emit(fact,a.var("n"))}
end)
group[#group+1]=a.guard(a.eq(a.var("n"),1),"missing local")
local outer,body=compose("Sequence",function()
    return {a.invoke("Inner"),a.set(a.actor(),"total",1)}
end)
local command=D.command("Run","",body)
command.declaration=outer
local run=D.procedure("Inner","",group)
run.declaration=inner
local results=D.query("Count","root:event","int",a.var("count"))
results=D.admit(results,{
    a.let("count",0),
    a.results(task,"child",a.arg("root"),a.cursor(),{
        a.assign("count",a.add(a.var("count"),1)),
    }),
})
local spec=graph:compile{
    entities={{id=1}},fields={{"total","int",0}},definitions={
        command,run,results,D.procedure(task,"",{}),D.fact(fact,"n:int"),D.fact("Observed",""),
    },rules={D.rule("after","Notice",fact,{a.emit("Observed")})},
}
local s=Session.open(arg[1],spec)
assert(s:submit(1,"Run",{}))
for _,host in ipairs({s,s:restore(s:save()),s:replay()}) do
    local root=host:events("Inner")[1]
    local first=host:events("Task")[1]
    local second=host:events("Task")[2]
    local parent=host:packet_of(root)
    local packet=host:packet_of(first)
    assert(parent~=packet and host:packet_of(second)==packet)
    assert(host:occurrence(packet).application.owner==inner.id)
    assert(host:occurrence(parent).application.owner==outer.id)
    assert(host:packet_of(host:occurrence(packet).parent)==parent)
    assert(host:packet_of(host:events("Changed")[1])==packet)
    local observed=host:events("Observed")[1]
    assert(host:packet_of(observed)==0)
    assert(host:query(1,"Count",{root})==2)
end
