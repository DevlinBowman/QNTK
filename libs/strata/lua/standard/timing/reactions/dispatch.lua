-- Capture matching bindings and controllers for a signal. Finish every private
-- ordering choice before publishing any of the signal's queued work.
local sequence=require("lua.sequence")
local a=require("lua.author")
local D=require("lua.standard.definition")
local collections=require("lua.standard.collections")
local ownerOrder=require("lua.standard.timing.reactions.owner_order")
local R={}
local subject,recipient=a.var("subject"),a.var("recipient")
local selected=a.var("selected")

local function deliver(spec,source,recipient,orderingOwner)
    if spec.capture then
        if orderingOwner then return spec.capture(selected,source,recipient,a.anchor(),orderingOwner) end
        return spec.capture(selected,source,recipient,a.anchor())
    end
    local args=spec.arguments(selected,source,a.anchor())
    local work=a.enqueue_by(spec.family,spec.key(selected),recipient,unpack(args))
    local apply={a.discard(work)}
    if spec.link then apply[#apply+1]=a.link(source) end
    return apply
end

local function append(steps,extra)
    for _,step in ipairs(extra) do steps[#steps+1]=step end
end

function R.orderPrompt(name)
    return name..".order"
end

local function schedule(spec)
    if spec.order=="owner" then return ownerOrder(spec,subject,deliver,R.orderPrompt(spec.name)) end
    local pool=a.var("eligible")
    local steps,order={},pool
    if spec.order=="controller" then
        steps,order=collections.select(R.orderPrompt(spec.name),recipient,pool)
    else
        assert(spec.order=="stable","expected controller or stable order")
    end
    local source=spec.source and spec.source(selected) or subject
    if not spec.subjects then
        steps[#steps+1]=a.each(order,"selected",deliver(spec,source,recipient))
    else
        steps[#steps+1]=a.each(order,"selected",{
            a.assign("members",a.append(a.var("members"),selected)),
            a.assign("sources",a.append(a.var("sources"),source)),
            a.assign("owners",a.append(a.var("owners"),recipient)),
        })
    end
    return steps
end

local function matches(spec)
    local candidate=a.var("candidate")
    local accept=a.routed(spec.family,spec.key(candidate))
    if spec.where then accept=a.both(accept,spec.where(candidate,subject)) end
    local gate=true
    if spec.active then gate=spec.active(subject) end
    local items=a.filter(spec.members(subject),"candidate",accept)
    if spec.eligible then
        local source=spec.source and spec.source(candidate) or subject
        local controller=spec.order=="owner" and spec.controller(subject,candidate,source) or recipient
        items=a.filter(items,"candidate",spec.eligible(candidate,source,controller))
    end
    local steps={}
    if spec.order~="owner" then steps[1]=a.let("recipient",spec.controller(subject)) end
    steps[#steps+1]=a.let("eligible",a.unique(items))
    steps[#steps+1]=a.when(a.lt(0,a.count(a.var("eligible"))),{
        a.when(a.negate(a.var("earned")),spec.before or {}),
        a.assign("earned",true),
        unpack(schedule(spec)),
    })
    return a.when(gate,steps)
end

local function grouped(spec)
    local index=a.var("index")
    local source=a.nth(a.var("sources"),index)
    local recipient=a.nth(a.var("owners"),index)
    local apply=deliver(spec,source,recipient)
    apply[#apply+1]=a.assign("index",a.add(index,1))
    return {
        a.let("members",a.empty()),a.let("sources",a.empty()),a.let("owners",a.empty()),
        a.each(spec.subjects,"subject",{matches(spec)}),
        a.let("index",1),a.each(a.var("members"),"selected",apply),
    }
end

function R.on(spec)
    assert((spec.subject~=nil)~=(spec.subjects~=nil),"choose one subject or an ordered collection")
    if spec.order=="owner" then
        assert(spec.subject and spec.owners and type(spec.owner)=="function" and type(spec.controller)=="function",
            "owner ordering requires a subject, participants, owner and controller selectors")
    end
    local body={a.let("earned",false)}
    if spec.subjects then append(body,grouped(spec))
    else append(body,{a.let("subject",spec.subject),matches(spec)}) end
    if spec.after then body[#body+1]=a.when(a.var("earned"),spec.after) end
    return D.rule("after",spec.name,spec.event,body)
end
-- Collect the possible members of a publication at setup. A final sibling
-- can have no listeners of its own and still complete another fact's group.
local function publication(steps,signals,include)
    local emitted,matched={},false
    for _,token in ipairs(a.lower(steps)) do
        if token.op=="emit" then
            emitted[#emitted+1]=token.name
            matched=matched or signals[token.name]
        end
    end
    if matched then
        for _,name in ipairs(emitted) do include(name) end
    end
end

function R.siblings(book,signals)
    local names,seen={},{}
    local function include(name)
        if seen[name] then return end
        names[#names+1]=name
        seen[name]=true
    end
    local function inspect(steps)
        for _,step in ipairs(sequence(steps or {},"program steps")) do
            if type(step)=="table" then
                if step.op=="publication" then
                    publication(step.steps,signals,include)
                else
                    inspect(step.inputs)
                    inspect(step.steps)
                end
            end
        end
    end
    for _,def in ipairs(sequence(book.definitions or {},"definitions")) do inspect(def.body) end
    for _,rule in ipairs(sequence(book.rules or {},"rules")) do inspect(rule.body) end
    return names
end
return require("lua.authoring.arguments").exports("S.Reactions.",R)
