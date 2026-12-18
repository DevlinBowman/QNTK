-- Preserve the declaration before work exists. Queries resolve exact links
-- even during a target prompt or after the originating entity has retired.
local a=require("lua.author")
local D=require("lua.standard.definition")
local E={admitted=1,stopped=2,cancelled=3,withdrawn=4}
local statuses={"admitted","stopped","cancelled","withdrawn"}
local committed="Declaration.committed"
local pushed="Declaration.pushed"
local finished="Declaration.finished"

local function index(field)
    local key=a.arg(field)
    return D.guarded_query("Declaration.by."..field,field..":event","event",
        a.negate(a.eq(key,a.opening())),a.history_by(committed,field,key),a.opening())
end

function E.library()
    local receipt=a.arg("commitment")
    local entry=a.var("push")
    local byWork=D.guarded_query("Declaration.by.work","work:event","event",a.is_event(pushed,entry),
        a.event_arg(pushed,entry,"commitment"),a.opening())
    local defs={
        D.fact(committed,"request:event actor:id source:id origin:id payment:event"),
        D.fact(pushed,"commitment:event work:event"),
        D.fact(finished,"commitment:event work:event outcome:int"),
        index("request"),index("payment"),
        D.admit(byWork,{a.let("push",a.history_by(pushed,"work",a.arg("work")))}),
        D.guarded_query("Declaration.payment","commitment:event","event",a.is_event(committed,receipt),
            a.event_arg(committed,receipt,"payment"),a.opening()),
        D.query("Declaration.push","commitment:event","event",a.history_by(pushed,"commitment",receipt)),
        D.query("Declaration.finish","commitment:event","event",a.history_by(finished,"commitment",receipt)),
    }
    local ownership=require("lua.standard.composition.ownership")
    for _,def in ipairs(defs) do ownership.mark(E,def) end
    return {definitions=defs}
end

-- A rule can amend or refuse any lookup. Follow the resulting commitment
-- in both directions, even when it names different work from the input.
function E.inspect(s,actor,field,key)
    assert(field=="work" or field=="request" or field=="payment","unknown declaration lookup")
    local id=s:query(actor,"Declaration.by."..field,{key})
    if id==0 then return end
    local inputs=s:inputsAt(id,committed)
    local push=s:query(actor,"Declaration.push",{id})
    local finish=s:query(actor,"Declaration.finish",{id})
    local result={request=inputs.request,actor=inputs.actor,source=inputs.source,origin=inputs.origin,
        commitment=id,payment=inputs.payment~=0 and inputs.payment or nil,
        packet=s:packet_of(id),status="committed"}
    if push~=0 then
        result.push=push
        result.work=s:inputsAt(push,pushed).work
        result.status="targeting"
    end
    if finish~=0 then
        result.finish=finish
        result.status=assert(statuses[s:inputsAt(finish,finished).outcome])
    end
    local request=s:entry(s:position(inputs.request))
    result.command=request.name
    if s:has_record("Declaration",request.name) then
        result.procedure=s:record("Declaration",request.name).procedure
    end
    return result
end

function E.outcome(session,actor,work)
    local result=session:work_state(work)
    result.work=work
    result.control=session:work_control(work)
    result.issue=session:work_issue(work)
    if session:defines("Declaration.by.work") then
        result.declaration=E.inspect(session,actor,"work",work)
    end
    if session:defines("Timing.earning") then
        result.earning=require("lua.standard.timing.reactions.evidence").inspect(session,actor,work)
    end
    result.packet=session:packet_of(work)
    return result
end
return E
