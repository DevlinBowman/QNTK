-- Track a stay independently of the lifetime of its subject. Departure can
-- join a larger publication while cleanup remains tied to the departed visit.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Symbol=require("lua.symbol")
local sequence=require("lua.sequence")
local P={}
local unit,visit=a.arg("unit"),a.arg("visit")
local none=a.opening()

local function append(out,steps)
    for _,step in ipairs(sequence(steps or {},"presence steps")) do out[#out+1]=step end
    return out
end

local function storage(name,spec,fields)
    local function field(key,kind,initial)
        local supplied=spec[key]
        if supplied then
            if Symbol.is(supplied) then assert(supplied.type==kind,"wrong presence field type for "..key) end
            return Symbol.name(supplied,"Field")
        end
        local id=name.."."..key
        fields[#fields+1]={id,kind,initial}
        return id
    end
    local r={present=field("present","bool",false),entry=field("entry","event",0),closing=field("closing","event",0)}
    if spec.release then r.releasing=field("releasing","bool",false) end
    assert(r.entry~=r.closing,"entry and closing must be distinct")
    return r
end

local function finish(r,spec)
    local owed=a.both(a.negate(a.eq(visit,none)),a.eq(a.get(unit,r.closing),visit))
    local steps={}
    if spec.temporary then steps[#steps+1]=a.let("retire",spec.temporary(unit)) end
    steps[#steps+1]=a.set(unit,r.closing,none)
    if spec.release then
        steps[#steps+1]=a.set(unit,r.releasing,true)
        append(steps,spec.release(unit,visit))
        steps[#steps+1]=a.set(unit,r.releasing,false)
    end
    if spec.temporary then
        steps[#steps+1]=a.when(a.var("retire"),{
            a.guard(a.negate(a.get(unit,r.present)),"cannot retire a new visit"),
            a.invoke("Creation.retire",unit),
        })
    end
    return D.procedure(r.finish,"unit:ref visit:event",{a.when(owed,{a.mandatory(steps)})})
end

local function spawn(r,spec)
    local closing=a.get(unit,r.closing)
    local prior={}
    if spec.temporary then
        prior[1]=a.require_available(a.negate(spec.temporary(unit)),spec.retiring or "departing temporary subject")
    end
    prior[#prior+1]=a.invoke(r.finish,unit,closing)
    local entry=spec.externalEntry and a.arg("entry") or a.anchor()
    local writes={a.set(unit,r.entry,entry),a.set(unit,r.present,true)}
    if spec.enter then append(writes,spec.enter(unit,entry)) end
    local steps={
        a.guard(a.negate(a.get(unit,r.present)),"already present"),
        a.guard(a.negate(a.eq(entry,none)),"missing entry event"),
    }
    if r.releasing then
        steps[#steps+1]=a.guard(a.negate(a.get(unit,r.releasing)),"release in progress")
    end
    steps[#steps+1]=a.when(a.negate(a.eq(closing,none)),prior)
    steps[#steps+1]=a.batch(writes)
    return D.procedure(r.spawn,spec.externalEntry and "unit:ref entry:event" or "unit:ref",steps)
end

local function operations(r)
    local p={}
    function p.present(subject) return a.get(subject,r.present) end
    function p.current(subject) return a.get(subject,r.entry) end
    function p.initial(subject,entry)
        return a.when(true,{
            a.guard(p.present(subject),"absent initial subject"),
            a.guard(a.eq(p.current(subject),none),"already initialized"),
            a.set(subject,r.entry,entry),
        })
    end
    function p.spawn(subject,entry)
        assert((entry~=nil)==r.externalEntry,"unexpected presence entry argument")
        if entry then return a.invoke(r.spawn,subject,entry) end
        return a.invoke(r.spawn,subject)
    end
    function p.leave(subject,writes)
        return a.batch(append({
            a.guard(p.present(subject),"absent subject"),
            a.guard(a.negate(a.eq(p.current(subject),none)),"missing visit"),
            a.set(subject,r.closing,p.current(subject)),
            a.set(subject,r.present,false),a.set(subject,r.entry,none),
        },writes))
    end
    function p.finish(subject,entry)
        assert(entry,"missing departed visit")
        return a.when(a.live(subject),{a.invoke(r.finish,subject,entry)})
    end
    return p
end

function P.define(name,spec)
    spec=spec or {}
    local fields={}
    local r=storage(name,spec,fields)
    r.spawn,r.finish=spec.spawn or name..".spawn",spec.finish or name..".finish"
    r.externalEntry=spec.externalEntry==true
    r.current=spec.current or name..".current"
    local p=operations(r)
    local key=spec.key or "unit"
    local current=D.query(r.current,key..":ref","event",p.current(a.arg(key)))
    p.definitions={spec.exportCurrent and D.export(current) or current,finish(r,spec),spawn(r,spec)}
    p.records,p.fields={Presence={[name]=r}},fields
    if not spec.split then
        r.despawn=name..".despawn"
        local steps={a.let("departing",p.current(unit)),p.leave(unit)}
        if spec.departed then append(steps,spec.departed(unit,a.var("departing"))) end
        steps[#steps+1]=p.finish(unit,a.var("departing"))
        p.definitions[#p.definitions+1]=D.procedure(r.despawn,"unit:ref",steps)
        function p.despawn(subject) return a.invoke(r.despawn,subject) end
    end
    return p
end

return require("lua.authoring.arguments").exports("S.Presence.",P)
