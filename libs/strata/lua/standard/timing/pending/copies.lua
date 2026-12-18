-- Compile independent copies of queued work. A game decides who may copy
-- what and which context changes. The original plan owns input lifetimes.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local C={}
local target,replace,copy=a.arg("target"),a.arg("replace"),a.var("copy.work")

-- The first override is applied during cloning so that a retired source
-- can be replaced before native reference validation.
local function create(proc,controller,overrides,allowCancelled)
    local function clone(op)
        local first=overrides[1]
        if first then return op(target,controller,proc,first[1],first[2]) end
        return op(target,controller)
    end
    local steps
    if allowCancelled then
        local live=a.var("copy.live")
        steps={
            a.let("copy.work",a.opening()),a.let("copy.live",a.has_work(target)),
            a.when(live,{a.assign("copy.work",clone(a.copy_pending))}),
            a.when(a.negate(live),{a.assign("copy.work",clone(a.copy_cancelled))}),
        }
    else
        steps={a.let("copy.work",clone(a.copy_pending))}
    end
    if not overrides[1] then
        steps[#steps+1]=a.require_available(a.matching_at(copy,proc),"unexpected copy definition")
    end
    for i=2,#overrides do
        local field=overrides[i]
        steps[#steps+1]=a.retarget_at(copy,proc,field[1],field[2])
    end
    return steps
end

local function publish(self,steps)
    local policy=self.policy
    for _,step in ipairs(sequence(policy.created or {},"program steps")) do steps[#steps+1]=step end
    local cause=a.work_of(a.anchor())
    steps[#steps+1]=a.emit(self.receipt,target,copy,cause,policy.owner or self.controller,self.controller)
end

local function adapter(self,proc,profile,spec)
    local plan,policy=spec.plan,self.policy
    local steps=create(proc,self.controller,sequence(spec.override or {},"copy overrides"),policy.allowCancelled)
    local committed=spec.committed and spec.committed(copy) or {}
    if plan then
        plan:selections(copy,proc,committed)
        steps[#steps+1]=a.when(replace,plan:reset(copy,proc))
    end
    publish(self,steps)
    local ctx={origin=spec.origin,source=spec.source,controller=self.controller}
    local slots=plan and plan:conversation(ctx,nil,true) or {}
    if #slots>0 then
        steps[#steps+1]=a.when(replace,{self.timing.admit(profile,{
            work=copy,proc=proc,slots=slots,policy=policy.policy or "fizzle",
            committed=committed,cancelled=policy.cancelled,
        })})
        steps[#steps+1]=a.when(a.negate(replace),committed)
    else
        for _,step in ipairs(committed) do steps[#steps+1]=step end
    end
    return D.procedure(self.name.."."..proc,self.signature,steps)
end

function C:add(key,proc,profile,spec)
    assert(profile.execution==self.timing.Queued,"copies require queued work")
    assert(type(key)=="number" and key>0 and key%1==0 and key<=2147483647,"invalid copy key")
    assert(not self.keys[key],"duplicate copy key")
    local allowed={plan=true,origin=true,source=true,override=true,committed=true}
    for field in pairs(spec or {}) do assert(allowed[field],"unknown copy field "..field) end
    local handler=adapter(self,proc,profile,spec or {})
    self.keys[key]=true
    local book=self.book
    book.definitions[#book.definitions+1]=handler
    book.routes[#book.routes+1]=D.route(self.name,key,handler.name)
end

function C:invoke(original,reselect,...)
    local key=self.policy.domain.keyOf(original)
    return a.dispatch(self.name,key,original,reselect,...)
end

function C.new(timing,name,policy)
    local allowed={domain=true,owner=true,controller=true,allowCancelled=true,params=true,receipt=true,
        from=true,created=true,cancelled=true,policy=true}
    for field in pairs(policy) do assert(allowed[field],"unknown copy policy "..field) end
    local domain=assert(policy.domain,"expected a pending domain")
    assert(domain.keyOf,"copy dispatch requires a pending key")
    assert(policy.allowCancelled==nil or type(policy.allowCancelled)=="boolean","invalid cancelled copy policy")
    local receipt=policy.receipt or domain.name.."Copied"
    local signature="target:event replace:bool"
    if policy.params then signature=signature.." "..policy.params end
    local definitions={
        D.fact(receipt,"original:event copy:event cause:event owner:ref controller:ref"),
        D.query(policy.from or domain.name.."CopiedFrom","work:event","event",a.copied_from(a.arg("work"))),
    }
    return setmetatable({timing=timing,name=name,signature=signature,keys={},policy=policy,
        controller=policy.controller or a.controller(),receipt=receipt,
        book={definitions=definitions,routes={}}},{__index=C})
end
return C
