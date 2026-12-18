-- Link fresh admissions to their earning facts and historical participants.
-- Native rules and trusted inspection share the same indexed work identities.
local a=require("lua.author")
local D=require("lua.standard.definition")
local T={}

-- Only an admitted occurrence receives the event that earned it. A copy has
-- its own identity and cannot inherit authority by copying an event argument.
function T.activation(work)
    return a.invoke("Timing.activation",work)
end

-- The receipt keeps historical identities after retirement. Copies never
-- acquire the earning of their parent by carrying the same arguments.
function T.earning(work)
    return a.invoke("Timing.earning",work)
end

-- Link work to its own live source. A game can name the receipt for
-- declared work alongside the standard earning receipt for reactions.
function T.source(name,declaration)
    local work=a.arg("work")
    local receipt,source=a.var("receipt"),a.var("source")
    local id=a.event_arg("Timing.earned",receipt,"source")
    local body={
        a.let("source",a.no_ref()),
        a.let("receipt",T.earning(work)),
        a.when(a.is_event("Timing.earned",receipt),{
            a.when(a.exists(id),{a.assign("source",a.some_ref(a.recover(id)))}),
        }),
    }
    if declaration then
        local event=assert(declaration.event)
        local declared=a.var("declaration")
        local subject=a.event_arg(event,declared,assert(declaration.field))
        body[#body+1]=a.let("declaration",a.history_by(event,assert(declaration.by),work))
        body[#body+1]=a.when(a.is_event(event,declared),{
            a.when(a.live(subject),{a.assign("source",a.some_ref(subject))}),
        })
    end
    return D.admit(D.query(name,"work:event","optional_ref",source),body)
end

function T.inspect(session,actor,work)
    local receipt=session:query(actor,"Timing.earning",{work})
    if receipt==0 then return nil end
    local row=session:inputsAt(receipt,"Timing.earned")
    local capture=session:query(actor,"Timing.capture",{work})
    return {work=work,cause=session:query(actor,"Timing.activation",{work}),receipt=receipt,
        capture=capture~=0 and capture or nil,
        binding=row.binding,source=row.source,subject=row.subject,controller=row.controller}
end

local function activation()
    local receipt=a.history_by("Timing.activated","work",a.arg("work"))
    return {kind="query",name="Timing.activation",params="work:event",result="event",body={
        a.let("receipt",receipt),a.let("cause",a.opening()),
        a.when(a.is_event("Timing.activated",a.var("receipt")),{
            a.assign("cause",a.event_arg("Timing.activated",a.var("receipt"),"cause")),
        }),
        a.finish(a.var("cause")),
    }}
end

function T.definitions()
    return {D.fact("Timing.activated","work:event cause:event"),activation(),
        D.fact("Timing.earned","work:event binding:id source:id subject:id controller:id"),
        D.query("Timing.earning","work:event","event",a.history_by("Timing.earned","work",a.arg("work")))}
end

function T.record(steps,profile,spec,work)
    if spec.activation then
        assert(profile.activation=="event" and not spec.work,"activation requires fresh event work")
        steps[#steps+1]=a.emit("Timing.activated",work,spec.activation)
    end
    if spec.earning then
        assert(spec.activation,"earning requires an activation")
        local earned=spec.earning
        steps[#steps+1]=a.emit("Timing.earned",work,assert(earned.binding),assert(earned.source),
            assert(earned.subject),a.work_controller(work,work))
    end
end
return T
