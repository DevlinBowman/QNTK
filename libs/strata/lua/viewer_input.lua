-- Resolve a player message against the current advertised options once.
-- Both speculation and commitment use the same native command or answer.
local progress=require("lua.progress")
local sequence=require("lua.sequence")
local symbol=require("lua.symbol")
local M={}

-- Shorthand and expanded routes both keep the admitted operation's identity.
function M.candidates(signatures,items)
    local candidates={}
    for i,item in ipairs(sequence(items,"viewer candidates")) do
        if type(item)=="string" or symbol.is(item) then
            candidates[i]={command=signatures:program(item)}
        elseif symbol.is(item.command) then
            local route={}
            for k,v in pairs(item) do route[k]=v end
            route.command=signatures:program(item.command)
            candidates[i]=route
        else candidates[i]=item end
    end
    return candidates
end

-- Hosts opt into publishing individual rule outcomes. Never return raw inputs, internal names or redirected values.
function M.reason(policy,candidate,decision)
    if candidate.offered then return end
    if decision.status~="blocked" and decision.status~="vetoed" then return end
    local command=policy and policy[candidate.command]
    local operation=command and command[decision.operation]
    return operation and operation[decision.reason]
end

function M.key(m)
    return {revision=m.revision,route=m.route,answer=m.answer,value=m.value,decline=m.decline}
end

function M.same(a,b)
    return a.revision==b.revision and a.route==b.route and a.answer==b.answer and a.value==b.value
        and a.decline==b.decline
end

function M.invalid(m)
    if m.decline~=nil and (m.decline~=true or not m.answer or m.value~=nil or m.route~=nil) then
        return "invalid decline"
    end
    if m.route~=nil and (type(m.route)~="string" or m.value~=nil) then return "invalid route" end
    if m.answer~=nil and type(m.answer)~="string" then return "invalid answer" end
    if m.value~=nil and type(m.value)~="number" and type(m.value)~="string" then return "invalid value" end
end

-- An intervention can settle a legal input and advance the revision even
-- though its proposed action never ran. Only mapped outcomes are public.
local function settled(ctx,candidate,value,_,signal)
    if value~=nil then return value end
    if signal and signal.committed then
        return 0,M.reason(ctx.surface.feedback,candidate,signal)
    end
end

local function answerValue(ctx,message)
    if not ctx.offer or message.answer~=ctx.snapshot.request.id then return end
    if message.decline then return ctx.offer.requirement=="may" or nil end
    if ctx.offer.choices then return ctx.answers[message.value] end
    local value=message.value
    if type(value)=="number" and value%1==0 and value>=ctx.offer.min and value<=ctx.offer.max then
        return value
    end
end

-- An offer authorizes an attempt. Its presence must not depend on a private command verdict.
function M.advertise(surface,candidate,inherited)
    assert(candidate.command,"route requires a command")
    if inherited or surface.disclosure~="legal" or candidate.offer~=nil then
        assert(not candidate.probe,"use offer for a public eligibility query")
        local offer=candidate.offer
        if offer==nil or offer==true then return nil,true end
        assert(type(offer)=="table" and offer.query and not offer.command,"expected a public offer query")
        return {query=offer.query,args=offer.args},true
    end
    return candidate.probe or (not candidate.expand and candidate or nil),false
end

function M.resolve(ctx,message)
    if message.answer then
        local value=answerValue(ctx,message)
        if value~=nil then
            return {command=ctx.offer.name,answer=value,decline=message.decline,
                offered=ctx.surface.disclosure~="legal"}
        end
    else
        local candidate=ctx.routes[message.route]
        if candidate and (not candidate.expand or candidate.direct) then
            return {command=candidate.command,args=candidate.args,preview=candidate.preview,offered=candidate.offered}
        end
    end
end

function M.apply(ctx,session,candidate)
    if candidate.decline then
        return settled(ctx,candidate,session:decline(ctx.actor,ctx.offer))
    end
    if candidate.answer~=nil then
        return settled(ctx,candidate,session:answer(ctx.actor,ctx.offer,candidate.answer))
    end
    local revision=ctx.snapshot.revision
    local result,outcome=settled(ctx,candidate,
        session:submit(ctx.actor,candidate.command,candidate.args or {},revision))
    if result==nil and session==ctx.session and not candidate.offered then
        progress.advertised(session,candidate.command,revision)
    end
    return result,outcome
end
return M
