-- Bind an interrupt to one live admission and one exact prompt. The rulebook
-- must authorize disclosure of the frozen offer separately from work control.
local a=require("lua.author")

return function(spec)
    local mode=spec.authority
    local control=mode=="control" or mode=="both"
    local choice=mode=="choice" or mode=="both"
    assert(control or choice,"expected choice, control or both")
    assert(spec.allowed~=nil,"missing transfer policy")
    local work=assert(spec.work,"missing work")
    local request=assert(spec.request,"missing request")
    local recipient=a.var("timing.recipient")
    local steps={
        a.guard(a.eq(a.request_event(),request),"stale request"),
        a.guard(a.eq(a.request_work(),work),"wrong work"),
        a.guard(a.matching_at(work,assert(spec.proc)),"work changed"),
        a.guard(spec.allowed,"transfer forbidden"),
        a.let("timing.recipient",assert(spec.recipient)),
    }
    if control then
        steps[#steps+1]=a.when(a.negate(a.eq(recipient,a.owner_at(work))),{a.handoff_at(work,recipient)})
    end
    if choice then
        steps[#steps+1]=a.when(a.negate(a.eq(recipient,a.chooser())),{a.transfer(recipient)})
    end
    return steps
end
