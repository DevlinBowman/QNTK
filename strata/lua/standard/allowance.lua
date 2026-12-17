-- Count uses per subject and opening. Expose remaining capacity to ordinary
-- costs and let a game renew a visible counter at explicit transitions.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.symbol")
local scope=require("lua.standard.allowance.scope")
local sequence=require("lua.sequence")
local M={}
local subject,amount=a.arg("subject"),a.arg("amount")

local function manual(q,r)
    r.renew=r.name..".renew"
    function q.boundary(item) return a.get(item,r.period) end
    function q.renew(item) return a.invoke(r.renew,item) end
    return D.procedure(r.renew,"subject:ref",{
        a.guard(a.eq(subject,a.original("subject")),"changed allowance subject"),
        a.batch({a.set(subject,r.field,0),a.set(subject,r.period,a.anchor())}),
    })
end

local function install(q,r,spec)
    local defs,writes={},{}
    if spec.manual then defs[#defs+1]=manual(q,r) end
    local used=a.get(subject,r.field)
    local opening=q.boundary(subject)
    local active=scope.active(opening)
    local current=active
    if not spec.manual then
        current=a.both(active,a.eq(a.get(subject,r.period),opening))
        writes[1]=a.set(subject,r.period,opening)
    end
    local count=q.used(subject)
    writes[#writes+1]=a.set(subject,r.field,a.add(count,amount))
    local steps={
        a.guard(a.eq(subject,a.original("subject")),"changed supplier"),
        a.guard(a.eq(amount,a.original("amount")),"changed allowance cost"),
        a.guard(a.between(amount,1,q.available(subject)),r.reason),
        a.batch(writes),
    }
    defs[#defs+1]=D.guarded_query(r.used,"subject:ref","int",current,used,0)
    defs[#defs+1]=D.guarded_query(q.available,"subject:ref","int",active,a.sub(r.limit,count),0)
    if spec.publish~=false then
        r.consumed=r.name..".consumed"
        defs[#defs+1]=D.fact(r.consumed,"subject:ref amount:int used:int boundary:event")
        steps[#steps+1]=a.emit(r.consumed,subject,amount,used,a.get(subject,r.period))
    end
    defs[#defs+1]=D.procedure(q.operation,"subject:ref amount:int",steps)
    q.definitions=defs
end

-- Freeze the request before an effect can suspend. Recheck the same opening
-- and its remaining capacity before charging a successful effect.
local function use(q,r,who,n,effects)
    local item,cost=a.var("allowance.subject"),a.var("allowance.cost")
    local steps={a.let("allowance.subject",who),a.let("allowance.cost",n),
        a.guard(a.between(cost,1,q.available(item)),r.reason)}
    steps[#steps+1]=a.let("allowance.opening",q.boundary(item))
    for _,step in ipairs(sequence(effects,"allowance effects")) do steps[#steps+1]=step end
    steps[#steps+1]=a.require_available(a.eq(a.var("allowance.opening"),q.boundary(item)),"allowance expired")
    steps[#steps+1]=q.spend(item,cost)
    return a.when(true,steps)
end

function M.define(name,spec)
    local limit=spec.limit
    assert(type(limit)=="number" and limit%1==0 and limit>0 and limit<=2147483647,"invalid allowance limit")
    local r={name=name,limit=limit,field=spec.field or name..".count",used=name..".used",
        available=name..".available",operation=name..".spend",reason=spec.reason or "insufficient allowance"}
    r.period=name..".period"
    local q={boundary=scope.boundary(spec),field=r.field,records={Allowance={[name]=r}},
        fields={{r.field,"int",0},{r.period,"event",0}},expose={[r.field]=spec.visibility}}
    if q.boundary then
        assert(not spec.visibility,"project the scoped usage query instead of the stored count")
        r.beat=spec.beat and spec.beat.query
    end
    q.available=S.define("Query",r.available,{params="subject:ref",returns="int"})
    q.operation=S.define("Operation",r.operation)
    function q.used(item) return a.invoke(r.used,item) end
    function q.exhausted(item) return a.eq(q.used(item),limit) end
    function q.spend(item,n) return a.invoke(q.operation,item,n) end
    function q.use(item,n,effects) return use(q,r,item,n,effects) end
    install(q,r,spec)
    return q
end
return require("lua.authoring.arguments").exports("S.Allowance.",M)
