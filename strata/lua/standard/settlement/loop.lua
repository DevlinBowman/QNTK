-- Own a single stabilization boundary for both scalar and simultaneous work.
-- Nested batches must publish their facts, but only the owner releases reactions.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local consequence=require("lua.standard.settlement.consequence")
local L={}
local due=a.var("settlement.due")
local waveNumber=a.var("settlement.wave")
local owner=a.var("settlement.owner")
local again=a.lt(0,a.count(due))

local function candidates(name,spec)
    local since=a.var("settlement.since")
    local pool=a.union(due,a.get(spec.scope,name..".pending"))
    pool=a.union(pool,a.invoke(name..".changes",since))
    if spec.affected then pool=a.union(pool,spec.affected(since,due)) end
    return a.invoke(name..".due",pool)
end

local function wave(name,spec,batch)
    local pending=a.get(spec.scope,name..".pending")
    local steps={a.let("settlement.since",a.cursor())}
    -- The simultaneous writes can also affect dependencies outside the first
    -- treatment group. Observe the initial commit through the end of wave one.
    if batch then
        steps[#steps+1]=a.when(a.eq(waveNumber,0),{
            a.assign("settlement.since",a.var("settlement.boundary")),
        })
    end
    steps[#steps+1]=a.assign("settlement.wave",a.add(waveNumber,1))
    for _,step in ipairs(consequence.wave(name,spec.consequence,due,batch)) do steps[#steps+1]=step end
    local update={
        a.assign("settlement.due",candidates(name,spec)),
        a.when(a.lt(0,a.count(pending)),{a.set(spec.scope,name..".pending",a.empty())}),
    }
    steps[#steps+1]=a.when(owner,update)
    return steps
end

local function receipt(name)
    return a.emit(name,a.anchor(),waveNumber,a.var("settlement.last"),a.var("settlement.boundary"))
end

local function run(name,spec,active,batch)
    local scope=spec.scope
    local more=a.both(owner,a.both(active,again))
    local steps={a.when(owner,{a.set(scope,name..".running",true)})}
    if batch then
        steps[#steps+1]=a.batch(sequence(batch.commit,"simultaneous writes"))
        steps[#steps+1]=a.assign("settlement.due",a.invoke(name..".due",a.var("settlement.subjects")))
    end
    steps[#steps+1]=a.stabilize(spec.limit or 65536,wave(name,spec,batch),more)
    steps[#steps+1]=a.when(owner,{a.set(scope,name..".running",false)})
    return a.mandatory({
        a.let("settlement.boundary",a.cursor()),
        a.let("settlement.owner",a.negate(a.get(scope,name..".running"))),
        a.let("settlement.wave",0),a.let("settlement.last",a.opening()),
        a.exclusive(steps),
        a.when(owner,{receipt(name..".settled")}),
        a.when(a.negate(owner),{receipt(name..".joined")}),
    })
end

function L.procedure(name,spec,active)
    local running=a.get(spec.scope,name..".running")
    local pending=a.get(spec.scope,name..".pending")
    return D.procedure(name,"subjects:list",{
        a.when(active,{
            a.let("settlement.due",a.invoke(name..".due",a.arg("subjects"))),
            a.when(again,{
                a.when(running,{a.set(spec.scope,name..".pending",a.union(pending,due))}),
                a.when(a.negate(running),{run(name,spec,active)}),
            }),
        }),
    })
end

function L.batch(name,spec,active,plan)
    assert(type(plan.apply)=="function","missing simultaneous treatment")
    return a.when(active,{
        a.let("settlement.subjects",(assert(plan.subjects,"missing simultaneous subjects"))),
        a.let("settlement.due",a.empty()),
        run(name,spec,active,plan),
    })
end
return L
