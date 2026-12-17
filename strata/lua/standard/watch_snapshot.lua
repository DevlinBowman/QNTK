-- Freeze ordered Watch matches for deferred work. Preview, capture and successful
-- commitment are separate so refused proposals and copied work spend no extra uses.
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard.watch")

local function construct(name,spec)
    local params=spec.params or ""
    local args={}
    for _,key in ipairs(D.parameters(params)) do args[#args+1]=a.arg(key) end
    local item,items=a.var("response"),a.var("responses")
    local pool=W.match(spec.kind,spec.subject,"candidate")
    if spec.other then pool=a.merge_ids(pool,W.match(spec.kind,spec.other,"candidate")) end
    if spec.where then pool=a.filter(pool,"response",spec.where(item)) end
    local preview=name..".matches"
    local receipt=name..".captured"
    local committed=name..".committed"
    local snapshot=a.arg("snapshot")
    local function read(event) return a.event_arg(receipt,event,"items") end
    local defs={
        D.guarded_query(preview,params,"list",a.has_value("watch",spec.kind),pool,a.empty()),
        D.fact(receipt,"items:list"),
        D.procedure(name..".capture",params,{
            a.let("responses",a.invoke(preview,unpack(args))),
            a.let("result",a.opening()),
            a.when(a.lt(0,a.count(items)),{a.assign("result",a.publish(receipt,items))}),
        },"event",a.var("result")),
        D.fact(committed,"snapshot:event"),
        D.procedure(name..".commit","snapshot:event",{
            a.guard(a.is_event(receipt,snapshot),"invalid Watch snapshot"),
            a.guard(a.eq(a.count_by(committed,"snapshot",snapshot),0),"Watch snapshot already committed"),
            a.each(read(snapshot),"response",W.consume(item)),
            a.emit(committed,snapshot),
        }),
    }
    return {definitions=defs,items=read,records={WatchSnapshot={[name]={
        matches=preview,capture=name..".capture",commit=name..".commit",receipt=receipt,committed=committed,
    }}}}
end
return require("lua.authoring.arguments").call("S.WatchSnapshot",construct)
