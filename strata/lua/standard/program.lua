-- Compose restricted effects on an existing queue entry. Trusted rules select
-- the editable entries and fragments, while each invocation owns its locals.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local P={}
local signature=require("lua.inputs").signature

-- Use a fresh caller even when the same fragment appears twice. An earlier
-- successful invocation cannot supply the completion of an unavailable one.
function P.completion(effect)
    return {
        a.let("timing.completed",false),
        a.results(effect,"timing.receipt",a.anchor(),a.cursor(),{
            a.assign("timing.completed",true),
        }),
    },a.var("timing.completed")
end

local function adapter(effect)
    assert(effect.kind=="ability" and (not effect.result or effect.result=="void"),"expected void Ability")
    local args={}
    for i,key in ipairs(D.parameters(effect.params)) do args[i]=a.arg(key) end
    local steps,completed=P.completion(effect.name)
    table.insert(steps,1,D.invoker(effect)(unpack(args)))
    local run=D.procedure(effect.name..".run",effect.params,steps,"bool",completed)
    run.declaration=effect.declaration
    return run
end

local function editor(name,proc,slot,field)
    local work,part,replace=a.arg("work"),a.arg("part"),a.arg("replace")
    local before,after=a.var("before"),a.var("after")
    return D.procedure(proc..".edit."..slot,"work:event part:ref replace:bool",{
        a.require_available(a.routed(name..".run",a.get(part,field)),"unknown fragment"),
        a.let("before",a.pending_at(work,proc,slot)),
        a.let("after",a.list(part)),
        a.when(a.negate(replace),{a.assign("after",a.append(before,part))}),
        a.when(a.negate(a.eq(before,after)),{
            a.retarget_at(work,proc,slot,after),
            a.emit(name..".changed",work,a.work_of(a.anchor()),replace,part,before,after),
        }),
    })
end

-- Match the fragment contract against the work that will run it. A live
-- reference can supply its identity. An identity alone cannot promise liveness.
local function project(work,params)
    local types,args={},{}
    for name,kind in signature(work) do types[name]=kind end
    for name,kind in signature(params) do
        local source=assert(types[name],"missing fragment input "..name)
        local value=a.arg(name)
        if source=="ref" and kind=="id" then value=a.id(value)
        else assert(source==kind,"incompatible fragment input "..name) end
        args[#args+1]=value
    end
    return args
end

local function arguments(fragments,spec)
    if not spec.work then return sequence(spec.args,"fragment arguments") end
    assert(not spec.args,"choose work or fragment arguments")
    local params=fragments[1].params
    for _,fragment in ipairs(fragments) do
        assert(fragment.params==params,"automatic binding requires matching fragment signatures")
    end
    return project(spec.work,params)
end

local function execution(name,field,base,slot,spec,args)
    local completed=a.var("program.completed")
    local key=a.var("program.key")
    local allowed=completed
    if spec.active~=nil then allowed=a.both(completed,spec.active) end
    return {completed=completed,apply={
        a.let("program.completed",true),
        a.each(a.arg(slot),"program.part",{
            a.when(allowed,{
                a.let("program.key",a.get(a.var("program.part"),field)),
                a.when(a.eq(key,0),{
                    a.assign("program.completed",D.invoker(base)(unpack(sequence(spec.base,"base arguments")))),
                }),
                a.when(a.lt(0,key),{
                    a.assign("program.completed",a.dispatch(name..".run",key,unpack(args))),
                }),
            }),
        }),
    }}
end

-- Resolve the current value from the newest indexed receipt. A copied
-- occurrence starts with its own binding, even when it inherits earlier edits.
local function evidence(name)
    local work=a.arg("work")
    local bound,changed=name..".bound",name..".changed"
    local initial=a.history_by(bound,"work",work)
    local latest=a.history_by(changed,"work",work)
    return {
        D.fact(bound,"work:event parts:list"),
        D.guarded_query(name..".initial","work:event","list",a.is_event(bound,initial),
            a.event_arg(bound,initial,"parts"),a.empty()),
        D.guarded_query(name..".current","work:event","list",a.is_event(changed,latest),
            a.event_arg(changed,latest,"after"),a.invoke(name..".initial",work)),
        D.fact(changed,"work:event cause:event replace:bool part:ref before:list after:list"),
        D.query(name..".count","work:event","int",a.count_by(changed,"work",work)),
        D.query(name..".change","work:event index:int","event",a.history_by(changed,"work",work,a.arg("index"))),
    }
end

function P.define(name,fragments)
    local field=name..".key"
    local defs,routes=evidence(name),{}
    local function register(family,key,def)
        defs[#defs+1]=def
        routes[#routes+1]=D.route(name.."."..family,key,def.name)
    end
    for i,fragment in ipairs(sequence(fragments,"fragments")) do
        register("run",i,adapter(fragment))
    end
    assert(#routes>0,"expected a fragment")
    local library={fields={{field,"int",0}},definitions=defs,routes=routes,field=field}
    function library.attach(key,proc,slot,effect,spec)
        local args=arguments(fragments,spec)
        register("edit",key,editor(name,proc,slot,field))
        local base=adapter(effect)
        defs[#defs+1]=base
        return execution(name,field,base,slot,spec,args)
    end
    function library.bind(work,proc,slot)
        return a.emit(name..".bound",work,a.pending_at(work,proc,slot))
    end
    function library.supports(key) return a.routed(name..".edit",key) end
    function library.edit(key,target,fragment,replace)
        return a.dispatch(name..".edit",key,target,fragment,replace)
    end
    return library
end

function P.changes(session,actor,name,work)
    local rows={}
    local count=session:query(actor,name..".count",{work})
    for i=1,count do
        local event=session:query(actor,name..".change",{work,count-i+1})
        local change=session:occurrence(event,name..".changed").inputs
        change.receipt=event
        change.replace=change.replace==1
        rows[i]=change
    end
    return rows
end
return require("lua.authoring.arguments").exports("S.Program.",P)
