-- A direct queue operation uses the authored slot even when resolutions
-- happen out of order. A copied item keeps provenance without claiming that slot.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local deliver=S.Symbols.define("Operation","Deliver")
local Task=S.Action "Task" {}
local Plan=S.Concept "Plan" {steps=S.Parameter.many(Task.check)}
local schedule=Task:define "Schedule" {
    build=function() return a.queue(a.actor(),deliver) end,
}
local capture=Task:define "Capture" {
    build=function() return a.enqueue(a.actor(),deliver) end,
}
local pair=Task:define "Pair" {
    build=function() return {a.queue(a.actor(),deliver),a.queue(a.actor(),deliver)} end,
}
local graph=S.Symbols.catalog()
local plan=Plan "Route" {steps={schedule{},schedule{},capture{},pair{}}}
local parts=Task:compose(plan,"steps",{},graph:scope(plan))
local start=D.command("Start","",{
    a.when(false,{parts[1]}),a.times(2,{parts[2]}),parts[4][1],parts[4][2],
},"event",parts[3])
start.declaration=plan
local w=a.arg("work")
local book=graph:compile{entities={{id=1},{id=2}},definitions={
    start,D.command("Next","work:event",{a.resolve_at(w)}),
    D.command("Transfer","work:event",{a.handoff_at(w,a.ref(2))}),
    D.command("Copy","work:event",{},"event",a.copy_at(w)),
    D.procedure(deliver,"",{a.emit("Arrived",a.controller())}),
    D.fact("Arrived","who:ref"),
    D.query("Packet","e:event","event",a.packet_of(a.arg("e"))),
    D.query("Item","depth:int","event",a.work_at(a.arg("depth"))),
}}
local s=Session.open(arg[1],book)
local third=assert(s:submit(1,"Start",{}))
local function queued(depth) return s:query(1,"Item",{depth}) end
local first,second,left,right=queued(5),queued(4),queued(3),queued(2)
local group=s:packet_of(left)
assert(group~=0 and group~=left and left~=right and group==s:packet_of(right))
assert(s:occurrence(group).application.site=="steps.4")
assert(first~=second and third~=second and first~=third)
local copy=assert(s:submit(1,"Copy",{first}))
assert(s:submit(1,"Transfer",{second}))
local order={right,second,copy,third,first,left}
for _,work in ipairs(order) do assert(s:submit(1,"Next",{work})) end
for _,host in ipairs({s,s:restore(s:save()),s:replay()}) do
    local events=host:events("Arrived")
    assert(#events==#order)
    for i,event in ipairs(events) do
        local item=order[i]
        local info=host:context(event)
        local grouped=item==left or item==right
        local packet=grouped and group or item
        assert(info.packet==packet and info.work==item and host:packet_of(item)==packet)
        assert(host:query(1,"Packet",{event})==packet)
        assert(host:inputsAt(event,"Arrived").who==(item==second and 2 or 1))
        local row=host:occurrence(item)
        if item==copy then
            assert(row.reference==first and not row.application)
        else
            assert(row.application.owner==plan.id)
            assert(row.application.site==(grouped and "steps.4" or item==third and "steps.3" or "steps.2"))
        end
    end
end
