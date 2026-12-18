-- Compile a game's precedence and cancellation rules over the existing pending work.
-- Inspect the live queue again on each decision so responses can change which item goes next.
local D=require("lua.standard.definition")
local a=require("lua.author")

local sequence=require("lua.sequence")

local function rank(tiers)
    assert(type(tiers)=="table" and #tiers>0,"resolution requires at least one tier")
    local entries,seen={},{}
    for index,tier in ipairs(sequence(tiers,"resolution tiers")) do
        assert(type(tier)=="table" and #tier>0,"expected a nonempty resolution tier")
        for _,operation in ipairs(sequence(tier,"pending operations")) do
            assert(type(operation)=="string","expected a pending operation name")
            assert(not seen[operation],"duplicate resolution rank for "..operation)
            seen[operation]=index
            entries[#entries+1]={name=operation,tier=index}
        end
    end
    return entries
end

local function ranked_selection(name,spec,query,boundary)
    local entries=rank(spec.tiers)
    assert(spec.tie=="oldest" or spec.tie=="newest","choose oldest or newest to break resolution ties")
    local select={op="ranked_work",name=name..".unranked",inputs={boundary or a.opening()},
        value=spec.tie=="newest" and 1 or 0}
    local definition=D.query(query,"","event",select)
    definition.resolution={name=name,entries=entries}
    return definition
end

local function selection(name,spec,query,boundary)
    local size=boundary and a.queued_since(boundary) or a.queued()
    if spec.tiers then
        assert(not spec.order,"use tie for ranked resolution")
        return ranked_selection(name,spec,query,boundary)
    end
    assert(not spec.tie,"tie requires resolution tiers")
    local order=spec.order or "newest"
    assert(order=="oldest" or order=="newest","invalid resolution order")
    if order=="newest" then
        if not boundary then return D.query(query,"","event",a.work_at(1)) end
        return D.guarded_query(query,"","event",a.earlier(boundary,a.work_at(1)),a.work_at(1),a.opening())
    end
    return D.guarded_query(query,"","event",a.lt(0,size),a.work_at(size),a.opening())
end

-- Share selection and cancellation between standalone resolution and a pass cycle.
return function(name,spec,query,boundary)
    local definitions={selection(name,spec,query,boundary)}
    local cancel=name..".cancel"
    if spec.cancelWhen then
        definitions[#definitions+1]=D.query(cancel,"work:event","bool",spec.cancelWhen(a.arg("work")))
    end
    if spec.started then
        assert(type(spec.started)=="string" and spec.started~="","expected resolution receipt name")
        definitions[#definitions+1]=D.fact(spec.started,"work:event controller:ref")
    end
    local function apply(work)
        local resolve={a.resolve_at(work)}
        if spec.started then table.insert(resolve,1,a.emit(spec.started,work,a.owner_at(work))) end
        if not spec.cancelWhen then return resolve end
        return {
            a.let("cancel",a.invoke(cancel,work)),
            a.when(a.var("cancel"),{a.cancel_at(work)}),
            a.when(a.negate(a.var("cancel")),resolve),
        }
    end
    return {definitions=definitions,apply=apply}
end
