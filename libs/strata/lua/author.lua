-- Build ordinary expression trees in Lua and lower them to the public instruction format at setup.
local sequence=require("lua.sequence")
local Symbol=require("lua.symbol")
local arguments=require("lua.authoring.arguments")
local pack=arguments.pack
local A = {}
local function node(op, name, inputs, member, value)
    return { op = op, name = name, inputs = inputs, member = member, value = value }
end

local function literal(value)
    if type(value) == "number" then return node("int", nil, nil, nil, value) end
    if type(value) == "boolean" then return node("bool", nil, nil, nil, value and 1 or 0) end
    assert(type(value) == "table" and value.op, "expected a Strata expression")
    return value
end

-- A scalar copied from a declaration keeps its source through inspection.
-- Lowering emits the same instruction as a handwritten literal.
function A.constant(symbol,field)
    assert(Symbol.is(symbol) and type(field)=="string","expected a declared constant")
    local value=symbol[field]
    local integer=type(value)=="number" and value%1==0 and value>=-2147483648 and value<=2147483647
    assert(integer or type(value)=="boolean","expected integer or boolean at "..symbol.id.."."..field)
    local token=literal(value)
    token.constant,token.property=symbol,field
    return token
end

function A.arg(key) return node("arg", key) end
function A.original(key) return node("original", key) end
function A.var(key) return node("local", key) end
function A.work_items(order) return node("work_items",order) end
function A.actor() return node("actor") end
function A.ref(id) return node("ref", nil, nil, nil, id) end
function A.has_member(field, owner, member) return node("has_member", field, {owner,member}) end
function A.owners(field, member) return node("owners", field, {member}) end
function A.assigned(field, member) return node("assigned", field, {member}) end
function A.lookup_pair(field,value,other,match)
    return node("lookup_pair",field,{value,match},other)
end
function A.unique_by(items,field) return node("unique_by",field,{items}) end
function A.has_value(field,value) return node("has_value",field,{value}) end
function A.lookup(field, value) return node("lookup", field, {value}) end
function A.get(id, field) return node("get", field, {id}) end
function A.last(name, key) return node("last", name, nil, key) end
function A.seen(name) return node("seen", name) end
function A.last_at(name, id, field) return node("last_at", name, {id}, field) end
function A.invoke(name, ...) return node("call", name, pack("a.invoke inputs",...)) end
function A.routed(family,key) return node("routed",family,{key}) end
function A.dispatch(family,key,...) return node("dispatch",family,pack("a.dispatch inputs",key,...)) end
function A.enqueue_by(family,key,owner,...) return node("enqueue_by",family,pack("a.enqueue_by inputs",key,owner,...)) end
function A.publish(name, ...) return node("publish", name, pack("a.publish inputs",...)) end
function A.emit(name, ...) return node("emit", name, pack("a.emit inputs",...)) end
function A.assign(key, value) return node("assign", key, {value}) end
function A.let(key, value) return node("let", key, {value}) end
function A.amend(key, value) return node("amend", key, {value}) end
function A.set(id, field, value) return node("set", field, {id, value}) end
function A.guard(value, why, parameter) return node("require", why, {value}, parameter) end
function A.veto(source,why) return node("veto",why,{source}) end
function A.test(value, why, parameter) return node("test", why, {value}, parameter) end
local branchError="a.when expects exactly two arguments (condition, steps) and has no fallback branch"
function A.when(condition,steps)
    if condition==nil or steps==nil then error(branchError,2) end
    return {op="if",inputs={condition},steps=steps}
end
A.when=arguments.call("a.when",A.when,branchError)
function A.discard(value) return node("drop", nil, {value}) end
function A.finish(...) return node("return", nil, pack("a.finish inputs",...)) end
function A.negate(value) return node("not", nil, {value}) end

for _, op in ipairs({"eq", "lt", "add", "sub", "mul", "div", "min", "max", "and", "or"}) do
    A[op] = function(a, b) return node(op, nil, {a, b}) end
end

for _, op in ipairs({"create","retire","live","entities","empty","append","erase","contains",
    "created_since","retired_since",
    "between","count","take","nth","shuffle","sample","abs","chooser","request_event","request_work","transfer","resolve","cancel","copy","finish_abilities",
    "no_ref","some_ref","ref_items","id","exists","recover","controller","queued","owner","handoff","link","linked","linked_work","linked_source","withdraw","withdraw_at",
    "unique","union","merge_ids","select_by","align","opening","earlier","latest","cursor","anchor","caused_by","publisher",
    "group_of","group_size","group_member","action_of","chain_of","work_of","work_at","has_work","waiting",
    "empty_events","work_position","work_transition","removed_work","copied_from","queue_revision","queue_removal","queued_since","copy_at","owner_at","handoff_at","cancel_at","resolve_at"}) do
    A[op] = function(...) return node(op, nil, pack(op.." inputs",...)) end
end

function A.work_is(work,status) return node("work_is",status,{work}) end
-- Keep an explicit false operand visible to type checking. Only an omitted
-- history bound or ordinal requests a default.
local function opening(bound)
    if bound==nil then return A.opening() end
    return bound
end
local function occurrence(ordinal)
    if ordinal==nil then return 1 end
    return ordinal
end
function A.work_controller(work,through) return node("work_controller",nil,{work,opening(through)}) end
function A.work_handoff(work,through) return node("work_handoff",nil,{work,opening(through)}) end
function A.work_end(work) return node("work_end",nil,{work}) end
function A.disposition(status) return node("disposition",status) end
function A.expire_at(work) return node("cancel_at","expired",{work}) end
function A.terminate_pending() return node("cancel","terminated") end
function A.choose(name, player, items) return node("choose", name, {player, items}) end
function A.prompt(name, player, low, high) return node("prompt", name, {player, low, high}) end
-- Allow an automatic answer only for a required question with one candidate.
function A.forced(question)
    local op=question.op
    assert(op=="choose" or op=="prompt" or op=="offer" or op=="offer_for"
        or op=="offer_event" or op=="offer_event_for","expected a direct question")
    return node(op,question.name,question.inputs,"forced")
end

-- The bound answer exists only inside the supplied branch.
function A.may(key,question,steps)
    return {op="provided",name=key,inputs={question},steps=assert(steps)}
end
function A.attempt(name, ...) return node("attempt", name, pack("a.attempt inputs",...)) end
function A.require_pool(chooser,minimum,eligible,reason)
    return node("require_pool",reason,{chooser,minimum,eligible})
end
function A.report_choice(chooser,minimum,eligible,policy)
    return node("report_choice",policy,{chooser,minimum,eligible})
end
function A.require_available(value,reason,parameter) return node("available",reason,{value},parameter) end
function A.deny(reason) return node("deny", reason) end
function A.rewrite(name, replacement) return node("rewrite", name, {}, replacement) end
function A.pending(name, key) return node("pending", name, {}, key) end
function A.matching(name) return node("matching", name) end
function A.offer_event(name,player,items,work)
    return node(work~=nil and "offer_event_for" or "offer_event",name,{player,items,work})
end
function A.offer(name,player,items,work)
    return node(work~=nil and "offer_for" or "offer",name,{player,items,work})
end
function A.enqueue(owner,name,...) return node("enqueue",name,pack("a.enqueue inputs",owner,...)) end
for _,op in ipairs({"copy_resolved","copy_cancelled","copy_pending"}) do
    A[op]=function(work,owner,name,key,value)
        assert((name==nil and key==nil and value==nil) or (name and key and value~=nil),"incomplete copy override")
        return node(op,name,{work,owner,value},key)
    end
end
function A.pending_at(work,name,key) return node("pending_at",name,{work},key) end
function A.matching_at(work,name) return node("matching_at",name,{work}) end
function A.rewrite_at(work,name,next) return node("rewrite_at",name,{work},next) end
function A.retarget_at(work,name,key,value) return node("retarget_at",name,{work,value},key) end
function A.queue(owner, name, ...) return node("queue", name, pack("a.queue inputs",owner, ...)) end
function A.retarget(name, key, value) return node("retarget", name, {value}, key) end
function A.ancestor(name, pos) return node("ancestor",name,{pos}) end
function A.event_result(name, pos) return node("event_result",name,{pos}) end
function A.retract(name, pos) return node("retract",name,{pos}) end
function A.again(name, pos) return node("again",name,{pos}) end
function A.events(name, key, since, through, steps)
    return {op="events",name=name,member=key,inputs={since,through},steps=steps}
end
-- Iterate the named completions belonging directly to one invocation.
function A.results(name,key,caller,through,steps)
    return {op="results",name=name,member=key,inputs={caller,through},steps=steps}
end
function A.history(name, ordinal) return node("history", name, {occurrence(ordinal)}) end
function A.changed(field,since) return node("changed",field,{since}) end
function A.history_through(name,through) return node("history_through",name,{through}) end
function A.events_by(name,member,value,since,through)
    if through==nil then through=A.cursor() end
    return node("events_by",name,{value,opening(since),through},member)
end
function A.history_by(name,member,value,ordinal)
    return node("history_by",name,{value,occurrence(ordinal)},member)
end
function A.is_event(name,handle) return node("is_event",name,{handle}) end
function A.outcomes(name,receipt,distinct) return node("outcomes",name,{receipt},distinct) end
function A.count_by(name,member,value,since)
    return node("count_by",name,{value,opening(since)},member)
end
function A.event_count(name, since) return node("event_count", name, {opening(since)}) end
function A.event_arg(name, pos, key) return node("event_arg", name, {pos}, key) end
function A.existed(pos,id) return node("existed",nil,{pos,id}) end
function A.at(pos, id, field) return node("at", field, {pos, id}) end
function A.publication(steps) return {op = "publication", steps = steps} end
function A.together(steps) return A.discard(A.publication(steps)) end
-- An unavailable operation cannot unwind through a mandatory procedure into an outer Ability.
function A.mandatory(steps) return {op="mandatory",steps=steps} end
-- Every nested operation must finish within this input before the host regains control.
function A.atomic(steps) return {op="atomic",steps=steps} end
-- A suspended decision inside this trusted scope admits only its answer.
function A.exclusive(steps) return {op="exclusive",steps=steps} end
function A.protected_choice() return node("protected_choice") end
function A.batch(steps) return {op = "batch", steps = steps} end
-- Run a trusted settlement pass at least once. Test for further work after each pass.
function A.stabilize(limit,steps,again)
    local body={}
    for i,step in ipairs(sequence(steps,"program steps")) do body[i]=step end
    assert(again~=nil,"missing continuation")
    body[#body+1]=again
    return {op="stabilize",inputs={limit},steps=body}
end
function A.times(count,steps) return {op="times",inputs={count},steps=steps} end
function A.each(list, key, steps) return {op = "each", name = key, inputs = {list}, steps = steps} end
function A.index_events(index,list,key,columns)
    return {op="index_events",name=key,member=index,inputs={list},steps=columns}
end
function A.group_heads(index) return node("group_heads",index) end
function A.group_key(index,head,column) return node("group_key",index,{head},nil,column) end
function A.group_members(index,head,target) return node("group_members",index,{head},target) end
-- Run ordinary steps per item and concatenate their event lists in input order.
function A.collect_events(list,key,steps,events)
    local body={unpack(sequence(steps,"program steps"))}
    body[#body+1]=assert(events,"missing event collection")
    return {op="collect_events",name=key,inputs={list},steps=body}
end
function A.flat_refs(list,key,items,mode)
    return {op="flat_refs",name=key,member=mode,inputs={list},steps={items}}
end
function A.any(list,key,test) return {op="any",name=key,inputs={list},steps={test}} end
function A.and_then(test,more) return {op="and_then",inputs={test},steps={more}} end
function A.map_refs(list,key,value) return {op="map_refs",name=key,inputs={list},steps={value}} end
function A.filter(list, key, test) return {op = "filter", name = key, inputs = {list}, steps = {test}} end
function A.scan(list,key,accumulator,steps,keep)
    local body={}
    for _,step in ipairs(sequence(steps,"program steps")) do body[#body+1]=step end
    assert(keep~=nil,"missing scan predicate")
    body[#body+1]=keep
    return {op="scan",name=key,member=accumulator,inputs={list},steps=body}
end
function A.within_limits(claims)
    local inputs={}
    for _,claim in ipairs(sequence(claims,"capacity claims")) do
        inputs[#inputs+1]=assert(claim.account,"missing account")
        inputs[#inputs+1]=assert(claim.limit,"missing limit")
        inputs[#inputs+1]=assert(claim.amount,"missing amount")
    end
    return node("within_limits",nil,inputs,nil,#claims)
end
-- Each pool supplies a runtime count and one ordered list of candidates.
function A.selection_options(reserved,pools,checkOnly)
    local inputs={reserved}
    for _,pool in ipairs(sequence(pools,"selection pools")) do
        inputs[#inputs+1]=assert(pool.items)
        inputs[#inputs+1]=assert(pool.count)
    end
    return node(checkOnly and "can_reserve" or "selection_options",nil,inputs,nil,#pools)
end
function A.distinct_options(reserved,...)
    return node("distinct_options",nil,pack("a.distinct_options inputs",reserved,...),nil,select("#",...))
end
function A.list(...)
    local items = A.empty()
    for _, item in ipairs(pack("list items",...)) do items = A.append(items, item) end
    return items
end

-- Use one instruction order for inspection, publication and lowering.
-- Unlinked bindings are leaves only during authoring.
local function walk(expression,inspect,compiled)
    if not compiled and Symbol.bound(expression) then return end
    local token=literal(expression)
    if compiled=="compact" and token.reduction then token=token.reduction end
    if compiled and token.constant~=nil then
        local expected=A.constant(token.constant,token.property)
        assert(expected.op==token.op and expected.value==token.value,
            "changed constant "..token.constant.id.."."..token.property)
    end
    for _,child in ipairs(sequence(token.inputs or {},"instruction inputs")) do walk(child,inspect,compiled) end
    inspect(token)
    if not token.steps then return end
    for _,step in ipairs(sequence(token.steps,"nested steps")) do walk(step,inspect,compiled) end
    if compiled then inspect(node("end")) end
end

function A.visit(steps,inspect)
    for _,step in ipairs(sequence(steps,"program steps")) do walk(step,inspect,false) end
end

function A.instructions(steps,compact,inspect)
    for _,step in ipairs(sequence(steps,"program steps")) do walk(step,inspect,compact and "compact" or true) end
end

function A.body(item,compact)
    return compact and item.reduction and item.reduction.body or item.body
end

-- Resolve only the outgoing instruction. A card can reuse its expression
-- tree in another declaration scope with different local bindings.
local function instruction(token,owners)
    if token.op=="measure" and owners then
        for _,key in ipairs(token.boundaries or {}) do Symbol.resolve(owners,key) end
    end
    if token.constant~=nil then
        local result=node(token.op,nil,nil,nil,token.value)
        result.applicationSite=token.applicationSite
        return result
    end
    local member=token.member
    if Symbol.is(member) then member=(Symbol.replacement(token,owners) or member).name end
    if token.programOwner then
        Symbol.target(owners,token)
        local result=node(token.op,token.name,token.inputs,member,token.value)
        result.sourceUse,result.applicationSite=token.sourceUse,token.applicationSite
        return result
    end
    if not Symbol.is(token.name) and member==token.member then return token end
    local copy={}
    for k,v in pairs(token) do copy[k]=v end
    if Symbol.is(token.name) then copy.name=Symbol.target(owners,token).name end
    copy.member=member
    return copy
end

function A.lower(steps,owners,compact)
    local out={}
    local function emit(token) out[#out+1]=instruction(token,owners) end
    A.instructions(steps,compact,emit)
    return out
end

arguments.exports("a.",A)
A.both,A.either=A["and"],A["or"]
return A
