-- Derive relationships and ordered transfers from native identity collections. One field owns membership.
local a = require("lua.author")
local reduce=require("lua.standard.collections.reduction")
local Symbol=require("lua.symbol")
local C = {}

-- An explicit list always wins. Only a whole roster implies a choice
-- between live responders and registered seats.
function C.items(value,role)
    assert(type(value)=="table","expected a roster, list query or list expression")
    if value.records and value.records.Participants then
        role=role or "members"
        assert(Symbol.is(value[role],"Query"),"expected a participant declaration")
        value=value[role]
    end
    if Symbol.is(value,"Query") then
        assert(not value.returns or value.returns=="list","expected a list query")
        assert(not value.params or value.params=="","supply the list query arguments")
        return value()
    end
    assert(value.op,"expected a roster, list query or list expression")
    return value
end

-- Pending selections retain identities after retirement. Check only those
-- identities before passing them to predicates that require live references.
function C.allLive(items)
    local retired=a.filter(items,"collection.member",a.negate(a.live(a.var("collection.member"))))
    return a.eq(a.count(retired),0)
end

function C.related(field, owner)
    return a.lookup(field,owner)
end

function C.remove(from,field,item)
    return a.set(from,field,a.erase(a.get(from,field),item))
end

function C.add(to,field,item)
    return a.set(to,field,a.append(a.get(to,field),item))
end

function C.transfer(from, source, to, destination, item)
    local original, receiving = a.get(from,source), a.get(to,destination)
    return a.batch({
        a.guard(a.contains(original,item),"missing source membership"),
        a.guard(a.negate(a.contains(receiving,item)),"duplicate destination membership"),
        C.remove(from,source,item),C.add(to,destination,item),
    })
end

function C.swap(left, right, field)
    return a.batch({a.set(left,field,a.get(right,field)),a.set(right,field,a.get(left,field))})
end

-- Explicit fields and initial values share one batch. Reject conflicting
-- designations at authoring time instead of choosing a winner at runtime.
function C.copy(from,to,keys,initial)
    local changes,seen={},{}
    local function add(key,value)
        key=Symbol.name(key,"Field")
        assert(value~=nil,"invalid field assignment")
        assert(not seen[key],"duplicate field "..key)
        seen[key]=true
        changes[#changes+1]=a.set(to,key,value)
    end
    for _,key in ipairs(keys) do add(key,a.get(from,key)) end
    for _,entry in ipairs(initial or {}) do add(entry[1],entry[2]) end
    return a.batch(changes)
end

-- Freeze a distinct candidate pool and collect exactly the requested number without replacement.
function C.select(name,chooser,items,amount)
    local pool,order,picked=a.var("pool"),a.var("ordered"),a.var("picked")
    local condition=amount~=nil or a.lt(1,a.count(pool))
    local steps={
        a.let("pool",a.unique(items)),a.let("ordered",a.empty()),
        a.let("required",amount or a.count(pool)),
        a.require_pool(chooser,a.var("required"),a.count(pool),"insufficient candidates"),
        a.each(a.take(pool,a.var("required")),"slot",{
            a.let("picked",a.nth(pool,1)),
            a.when(condition,{a.assign("picked",a.choose(name,chooser,pool))}),
            a.assign("ordered",a.append(order,picked)),a.assign("pool",a.erase(pool,picked)),
        }),
    }
    return steps,order
end

function C.reorder(owner,field,chooser)
    local subject,before=a.var("order.owner"),a.var("order.before")
    local items=a.get(subject,field)
    local steps={
        a.let("order.owner",owner),a.let("order.before",items),
        a.guard(a.eq(before,a.unique(before)),"duplicate membership"),
    }
    local choices,ordered=C.select("next",chooser,before)
    for _,step in ipairs(choices) do steps[#steps+1]=step end
    steps[#steps+1]=a.require_available(a.eq(items,before),"ordering changed")
    steps[#steps+1]=a.set(subject,field,ordered)
    return steps
end

function C.subset(items,allowed)
    local excluded=a.filter(items,"member",a.negate(a.contains(allowed,a.var("member"))))
    return a.eq(a.count(excluded),0)
end

function C.query(name,params,spec)
    local item=a.var("item")
    local function iterate(steps) return a.each(spec.items,"item",steps) end
    local matches=spec.where and spec.where(item)
    local value=item
    if spec.value then value=spec.value(item) end
    return reduce(name,params,spec.reduce,iterate,matches,value)
end

return require("lua.authoring.arguments").exports("S.Collections.",C)
