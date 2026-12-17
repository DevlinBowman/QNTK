-- Compile a bounded count into one projection shared by direct adjustments
-- and simultaneous writes. The enclosing game can publish its own outcomes.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Symbol=require("lua.symbol")
local Q={}

local function count(value)
    assert(type(value)=="number" and value%1==0 and value>=0 and value<=2147483647,"invalid quantity bound")
    return value
end

local function storage(name,spec)
    local minimum=count(spec.minimum or 0)
    local maximum=spec.maximum and count(spec.maximum)
    assert(not maximum or minimum<=maximum,"inverted quantity bounds")
    local field=spec.field or name
    local fields,expose={},{}
    local initial=spec.initial
    if Symbol.is(field) then
        assert(Symbol.is(field,"Field") and field.type=="int","expected integer quantity field")
        assert(initial==nil and spec.visibility==nil,"existing field owns initial value and visibility")
        initial=field.initial
    else
        initial=initial or minimum
        fields[1]={field,"int",initial}
        expose[field]=spec.visibility
    end
    assert(count(initial)>=minimum and (not maximum or initial<=maximum),"initial quantity outside bounds")
    return {field=Symbol.name(field,"Field"),minimum=minimum,maximum=maximum,
        current=name..".current",project=name..".project",change=spec.change or name..".change"},fields,expose
end

local function adjustment(r,spec,subject)
    local key=spec.subject or "subject"
    local n,before=a.arg("amount"),a.var("quantity.before")
    local after=a.get(subject,r.field)
    local applied=a.sub(after,before)
    local body={a.guard(a.eq(subject,a.original(key)),"changed quantity subject"),
        a.let("quantity.before",after),a.set(subject,r.field,a.invoke(r.project,subject,n)),
        a.let("quantity.applied",applied)}
    local result=a.var("quantity.applied")
    if r.changed then
        body[#body+1]=a.emit(r.changed,subject,before,a.original("amount"),n,after,result)
    end
    return D.procedure(r.change,key..":ref amount:int",body,"int",result)
end

-- Preserve the original field symbol when a read crosses into a condition,
-- a dependency list or an outcome predicate.
function Q.field(value)
    if type(value)=="table" and value.records and value.records.Quantity then
        assert(value.records.Quantity[value.name],"expected a single quantity")
        return value.field
    end
    Symbol.name(value,"Field")
    return value
end

function Q.define(name,spec)
    spec=spec or {}
    local r,fields,expose=storage(name,spec)
    local field=spec.field or name
    local q={name=name,field=field,fields=fields,expose=expose,records={Quantity={[name]=r}}}
    local subject=a.arg(spec.subject or "subject")
    function q.value(item) return a.get(item,field) end
    function q.project(item,delta) return a.invoke(r.project,item,delta) end
    function q.write(item,delta) return a.set(item,field,q.project(item,delta)) end
    function q.change(item,delta) return a.invoke(r.change,item,delta) end
    local prior=q.value(subject)
    local delta=a.max(a.sub(r.minimum,prior),a.arg("amount"))
    -- Bound the delta before adding so a capped gain cannot overflow first.
    if r.maximum then delta=a.min(delta,a.sub(r.maximum,prior)) end
    local params=(spec.subject or "subject")..":ref"
    local defs={D.query(r.current,params,"int",prior),
        D.query(r.project,params.." amount:int","int",a.add(prior,delta))}
    if spec.publish~=false then
        r.changed=name..".changed"
        q.changed=r.changed
        defs[#defs+1]=D.fact(r.changed,"subject:ref before:int requested:int effective:int after:int applied:int")
    end
    defs[#defs+1]=adjustment(r,spec,subject)
    q.definitions=defs
    return q
end

return require("lua.authoring.arguments").exports("S.Quantity.",Q)
