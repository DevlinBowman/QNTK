-- Settle mandatory work in bounded waves over affected identities. A nested
-- request joins the current pass. Delivery resumes only after stability.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local consequence=require("lua.standard.settlement.consequence")
local Symbol=require("lua.symbol")
local dependencies=require("lua.standard.settlement.dependencies")
local S={affected=consequence.affected}
local subjects=a.arg("subjects")
local loop=require("lua.standard.settlement.loop")
-- Reject a lone candidate at the publishing boundary, before constructing
-- a list or invoking settlement. The procedure rechecks on actual admission.
local function subscriptions(name,spec,active)
    local rules={}
    for _,signal in ipairs(sequence(spec.on or {},"settlement events")) do
        if signal.records and (signal.records.Quantity or signal.records.Condition) then
            local event=assert(signal.changed,"expected a published subject change")
            signal={event=event,subject=a.arg("subject")}
        end
        local event=assert(signal.event,"missing settlement event")
        local unit=a.var("settlement.candidate")
        local test=spec.consequence.when(unit)
        local submit=a.when(test,{a.invoke(name,a.list(unit))})
        rules[#rules+1]=D.rule("after",signal.name or name..".on."..Symbol.name(event),event,{
            a.when(active,{
                a.let("settlement.candidate",(assert(signal.subject,"missing settlement subject"))),
                a.when(a.live(unit),{submit}),
            }),
        })
    end
    return rules
end

local function normalize(input)
    local spec={}
    for key,value in pairs(input) do spec[key]=value end
    if input.condition then
        assert(not input.consequence,"choose a condition or a consequence")
        spec.consequence={when=assert(input.condition.test,"expected a condition"),treatments=input.treatments}
    end
    assert(spec.consequence,"missing settlement consequence")
    return spec
end

function S.define(name,input)
    local spec=normalize(input)
    assert(spec.scope,"missing settlement scope")
    local rule=consequence.define(spec.consequence)
    local active=spec.active
    if active==nil then active=true end
    local treatments={}
    for _,item in ipairs(rule.treatments) do treatments[#treatments+1]=item.name end
    local rules=subscriptions(name,spec,active)
    local triggers={}
    for _,rule in ipairs(rules) do triggers[rule.on]=triggers[rule.on] or rule.name end
    local due,predicate,subject=consequence.selection(rule,subjects)
    local library=D.compose(input.condition or {},{
        rules=rules,
        fields={{name..".running","bool",false},{name..".pending","list",0}},
        definitions={
            D.fact(name..".treated","start:event wave:int index:int subjects:list previous:event"),
            D.fact(name..".settled","start:event waves:int last:event since:event"),
            D.fact(name..".joined","start:event waves:int last:event since:event"),
            D.query(name..".busy","","bool",a.get(spec.scope,name..".running")),
            D.guarded_query(name..".due","subjects:list","list",active,due,a.empty()),
            dependencies.query(name,predicate,subject,spec),
            loop.procedure(name,spec,active),
        },
        records={Settlement={[name]={triggers=triggers,treatments=treatments,
            condition=Symbol.is(rule.when,"Query") and rule.when.name or nil,
            busy=name..".busy",due=name..".due",treated=name..".treated",settled=name..".settled",joined=name..".joined"}}},
    })
    library.name,library.settled=name,name..".settled"
    function library.busy() return a.invoke(name..".busy") end
    function library.due(items) return a.invoke(name..".due",items) end
    function library.settle(items) return a.invoke(name,items) end
    function library.batch(plan) return loop.batch(name,spec,active,plan) end
    return library
end

-- An immutable chain allows trusted inspection after the last subject retires.
function S.inspect(session,name,event)
    local spec=session:record("Settlement",name)
    local release=session:occurrence(event)
    assert(release.name==spec.settled or release.name==spec.joined,"expected settlement receipt")
    local start,count,current=release.inputs.start,release.inputs.waves,release.inputs.last
    local waves={}
    for i=1,count do waves[i]={} end
    while current~=0 do
        local row=session:occurrence(current)
        local treatment=row.inputs
        assert(row.name==spec.treated and treatment.start==start,"broken treatment link")
        table.insert(waves[treatment.wave],1,{event=current,treatment=spec.treatments[treatment.index],
            subjects=treatment.subjects})
        current=treatment.previous
    end
    local result={start=start,waves=waves}
    if release.name==spec.settled then result.settled=event else result.joined=event end
    return result
end

function S.cancelPending()
    return a.times(a.queued(),{a.terminate_pending()})
end

function S.terminal(spec)
    local steps={a.finish_abilities(),S.cancelPending()}
    for _,step in ipairs(sequence(spec.cleanup or {},"terminal cleanup")) do steps[#steps+1]=step end
    if spec.cleanup and #spec.cleanup>0 then
        steps[#steps+1]=S.cancelPending()
    end
    return D.rule("after",assert(spec.name),assert(spec.event),steps)
end
return require("lua.authoring.arguments").exports("S.Settlement.",S)
