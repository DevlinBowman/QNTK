-- Store dynamic behavior as ordinary journaled entities. A zero limit means no use or scope limit on that axis.
local sequence=require("lua.sequence")
local a = require("lua.author")
local D = require("lua.standard.definition")
local expiration=require("lua.standard.time.scheduling.expiration")
local W = {}
local id = a.var("binding")
local function field(key) return a.get(id,key) end

local function active(item)
    return a.both(a.lt(0,a.get(item,"watch")),a.both(a.live(a.get(item,"holder")),
        a.both(a.live(a.get(item,"source")),a.live(a.get(item,"subject")))))
end

local function cleanup(test,candidates)
    return a.each(candidates,"binding",{
        a.when(a.both(a.lt(0,field("watch")),test),{a.retire(id)}),
    })
end

local function controlled()
    local item=a.arg("item")
    return a.guard(a.both(active(item),a.eq(a.get(item,"holder"),a.controller())),"uncontrolled registration")
end

-- An origin is historical evidence. Only the anchor and subject participate
-- in endpoint cleanup. Plain Bind uses its source for both roles.
local function registration(name,explicit)
    local params="kind:int source:ref subject:ref uses:int untilScope:int strength:int"
    if explicit then params=params.." origin:id" end
    local origin=explicit and a.arg("origin") or a.id(a.arg("source"))
    return D.procedure(name,params,{
        a.guard(a.lt(0,a.arg("kind")),"invalid watch"),
        a.guard(a.negate(a.lt(a.arg("uses"),0)),"invalid uses"),
        a.guard(a.negate(a.lt(a.arg("untilScope"),0)),"invalid scope"),
        a.let("binding",a.create()),
        a.set(id,"watch",a.arg("kind")),a.set(id,"source",a.arg("source")),
        a.set(id,"subject",a.arg("subject")),a.set(id,"holder",a.controller()),
        a.set(id,"boundAt",a.anchor()),a.set(id,"bindingOrigin",origin),
        a.set(id,"strength",a.arg("strength")),a.set(id,"uses",a.arg("uses")),
        a.set(id,"untilScope",a.arg("untilScope")),
    },"ref",id)
end

function W.assign(spec)
    return a.invoke("BindFrom",assert(spec.kind),assert(spec.anchor),assert(spec.subject),
        spec.uses or 0,spec.scope or 0,spec.strength or 0,assert(spec.origin))
end

function W.library(default)
    return {
        fields={{"watch","int",0},{"source","ref",default},{"subject","ref",default},
            {"bindingOrigin","id",default},{"holder","ref",default},{"boundAt","event",0},
            {"uses","int",0},{"untilScope","int",0},{"strength","int",0}},
        definitions={
            D.fact("Binding.expired","boundary:event items:list"),
            registration("Bind",false),registration("BindFrom",true),
            D.procedure("Revoke","item:ref",{controlled(),a.retire(a.arg("item"))}),
            D.procedure("TransferBinding","item:ref recipient:ref",{
                controlled(),a.set(a.arg("item"),"holder",a.arg("recipient")),
            }),
            D.procedure("ReleaseBindings","endpoint:ref",{
                cleanup(true,a.lookup("source",a.arg("endpoint"))),
                cleanup(true,a.lookup("subject",a.arg("endpoint"))),
            }),
            D.procedure("Expire","scope:int",{
                a.guard(a.lt(0,a.arg("scope")),"expected a finite scope"),
                cleanup(true,a.lookup("untilScope",a.arg("scope"))),
            }),
        },
    }
end

local function expire(name,event,scope,where,source,settled)
    assert(scope>0,"expected a finite scope")
    return expiration.rule(name,{
        event=event,settled=settled,since="boundAt",
        candidates=source and a.lookup_pair("source",source,"untilScope",scope) or a.lookup("untilScope",scope),
        where=function(item)
            local bound=a.lt(0,a.get(item,"watch"))
            return where and a.both(bound,where(item)) or bound
        end,
        apply=function(pool) return {a.each(pool,"binding",{a.retire(id)})} end,
    },"Binding.expired")
end

function W.expire_at(name,event,scope,where,settled)
    return expire(name,event,scope,where,nil,settled)
end

function W.expire_source(name,event,source,scope,where)
    return expire(name,event,scope,where,assert(source))
end

function W.release(item)
    return a.invoke("ReleaseBindings",item)
end

function W.match(kind,target,key)
    local candidate=a.var(key)
    return a.filter(a.lookup_pair("watch",kind,"subject",target),key,active(candidate))
end

function W.applies(binding,kind,target)
    return a.both(active(binding),a.both(a.eq(a.get(binding,"watch"),kind),
        a.eq(a.get(binding,"subject"),target)))
end

function W.consume(binding)
    local uses=a.get(binding,"uses")
    return {a.when(a.lt(0,uses),{
        a.set(binding,"uses",a.sub(uses,1)),
        a.when(a.eq(uses,0),{a.retire(binding)}),
    })}
end

-- Freeze eligibility at publication, then recheck liveness and conditions before spending each grant.
function W.listen(name,event,kind,target,respond,where)
    local steps={a.let("captured",field("source")),a.let("holder",field("holder")),
        a.let("strength",field("strength"))}
    for _,step in ipairs(W.consume(id)) do table.insert(steps,step) end
    local response=respond(a.var("captured"),a.var("holder"),a.var("strength"))
    for _,step in ipairs(sequence(response,"program steps")) do table.insert(steps,step) end
    local test=a.both(active(id),a.earlier(field("boundAt"),a.anchor()))
    if where then test=a.both(test,where(id)) end
    return D.rule("after",name,event,{
        a.each(W.match(kind,target,"candidate"),"binding",{
            a.when(a.live(id),{a.when(test,steps)}),
        }),
    })
end

return require("lua.authoring.arguments").exports("S.Bindings.",W)
