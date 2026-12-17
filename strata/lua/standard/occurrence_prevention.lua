-- Claim response bindings once per occurrence, then apply their full prevention
-- to every matched result. A captured identity remains evidence after consumption.
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard.watch")
local subject=a.arg("subject")
local binding=a.var("response")
local responses=a.var("responses")

local function matches(spec)
    local pool=W.match(spec.kind,subject,"candidate")
    if not spec.applies then return pool end
    return a.filter(pool,"response",spec.applies(binding))
end

-- Read only this request's application rows, including retired grantors.
local function total(name)
    local fact=name..".used"
    local request,origin=a.arg("request"),a.arg("source")
    local row,index,used=a.var("row"),a.var("index"),a.var("used")
    return {kind="query",name=name..".total",params="request:event source:id",result="int",body={
        a.let("used",0),a.let("index",1),
        a.times(a.count_by(fact,"request",request),{
            a.let("row",a.history_by(fact,"request",request,index)),
            a.when(a.eq(a.event_arg(fact,row,"source"),origin),{
                a.assign("used",a.add(used,a.event_arg(fact,row,"used"))),
            }),
            a.assign("index",a.add(index,1)),
        }),
        a.finish(used),
    }}
end

local function receipt(name)
    local request,target,amount=a.arg("request"),a.arg("target"),a.arg("amount")
    local left=a.var("left")
    local function prior(key) return a.at(request,a.id(binding),key) end
    return D.procedure(name..".apply","request:event target:ref amount:int matches:list",{
        a.guard(a.negate(a.lt(amount,0)),"negative prevention request"),
        a.let("left",amount),
        a.each(a.arg("matches"),"response",{
            a.emit(name..".used",request,a.id(binding),prior("bindingOrigin"),target,amount,left,
                a.eq(prior("uses"),1),prior("boundAt")),
            a.assign("left",0),
        }),
    },"int",left)
end

-- A cohort and its individual subjects use disjoint endpoints. Capture the
-- cohort once and freeze individual matches before calculating any result.
local function capture(name,spec)
    local scope=assert(spec.scope,"expected occurrence endpoint")
    local claim=name..".claim"
    local any=a.has_value("watch",spec.kind)
    local global,recipient=a.var("globalResponses"),a.var("recipient")
    local args={}
    for _,key in ipairs(D.parameters(spec.params)) do args[#args+1]=a.arg(key) end
    local function collect(unit) return a.invoke(claim,unit,unpack(args)) end
    local function single(target)
        return {
            a.let("responses",a.empty()),
            a.when(any,{
                a.guard(a.negate(a.eq(scope,target)),"reserved response endpoint"),
                a.assign("responses",a.merge_ids(collect(scope),collect(target))),
            }),
        }
    end
    local function group(targets,calculate)
        local receipt=a.var("claimed")
        local unit=a.var("unit")
        return {
            a.let("watching",any),
            a.when(a.negate(a.var("watching")),{
                a.each(targets,"unit",{a.discard(calculate(unit,a.empty()))}),
            }),
            a.when(a.var("watching"),{
                a.guard(a.negate(a.contains(targets,scope)),"reserved response endpoint"),
                a.let("globalResponses",collect(scope)),
                a.each(targets,"unit",{a.discard(collect(unit))}),
                a.results(claim,"claimed",a.anchor(),a.cursor(),{
                    a.let("recipient",a.event_arg(claim,receipt,"subject")),
                    a.when(a.negate(a.eq(recipient,scope)),{
                        a.discard(calculate(recipient,a.merge_ids(global,a.event_result(claim,receipt)))),
                    }),
                }),
            }),
        }
    end
    return single,group
end

return function(name,spec)
    local single,group=capture(name,spec)
    local params="subject:ref"
    if spec.params then params=params.." "..spec.params end
    local preview=name..".matches"
    local args={subject}
    for _,key in ipairs(D.parameters(spec.params)) do args[#args+1]=a.arg(key) end
    local claim=D.procedure(name..".claim",params,{
        a.let("responses",a.invoke(preview,unpack(args))),
        a.each(responses,"response",W.consume(binding)),
    },"list",responses)
    local used="request:event binding:id source:id target:ref available:int used:int removed:bool registration:event"
    return {
        single=single,group=group,
        definitions={D.query(preview,params,"list",matches(spec)),claim,receipt(name),D.fact(name..".used",used),total(name)},
        records={Prevention={[name]={matches=preview,claim=name..".claim",apply=name..".apply",receipt=name..".used",total=name..".total"}}},
    }
end
