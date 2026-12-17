-- Freeze registrations predating a boundary, then apply one treatment to
-- that group. Renewals created by earlier listeners survive the same event.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local E={}

local function candidates(spec)
    if spec.candidates then
        assert(spec.field==nil and spec.value==nil,"choose one expiration bucket")
        return spec.candidates
    end
    assert(spec.value~=nil,"missing expiration bucket")
    return a.lookup(assert(spec.field),spec.value)
end

-- Use the public query for keyed treatment too. A later settlement carries
-- only the boundary, so take the selection keys from the opening signal.
local function bucket(spec,pending,boundary)
    if not pending then return candidates(spec) end
    local args={}
    for i,key in ipairs(D.parameters(spec.params)) do
        args[i]=a.event_arg(spec.event,boundary,key)
    end
    return a.invoke(pending,unpack(args))
end

function E.rule(name,spec,receipt,pending)
    local item=a.var("expiry.item")
    local pool=a.var("expiry.pool")
    local signal=assert(spec.event)
    local boundary=spec.settled and a.arg("boundary") or a.anchor()
    local due=a.earlier(a.get(item,assert(spec.since)),boundary)
    if spec.where then due=a.both(due,spec.where(item)) end
    local apply={}
    for _,step in ipairs(sequence(spec.apply(pool),"expiry treatment")) do apply[#apply+1]=step end
    apply[#apply+1]=a.emit(receipt,boundary,pool)
    local steps={}
    if spec.settled then
        steps[1]=a.guard(a.both(a.is_event(signal,boundary),a.earlier(boundary,a.anchor())),"invalid expiration boundary")
    end
    steps[#steps+1]=a.let("expiry.pool",a.filter(bucket(spec,pending,boundary),"expiry.item",due))
    steps[#steps+1]=a.when(a.lt(0,a.count(pool)),{a.mandatory({a.exclusive(apply)})})
    return D.rule("after",name,spec.settled or signal,steps)
end

function E.define(name,spec)
    local receipt=name..".expired"
    local pending=name..".pending"
    return {
        definitions={
            D.query(pending,spec.params or "","list",candidates(spec)),
            D.fact(receipt,"boundary:event items:list"),
        },
        rules={E.rule(name,spec,receipt,pending)},
        records={Expiration={[name]={signal=spec.event,settled=spec.settled,pending=pending,params=spec.params or "",expired=receipt}}},
    }
end
return require("lua.authoring.arguments").exports("S.Time.",E)
