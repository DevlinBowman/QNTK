-- Reconsider a proposal after every decision. A fresh binding can join and a
-- withdrawn one can leave, while the same identity never gets a second turn.
local a=require("lua.author")
local D=require("lua.standard.definition")
local considered,current=a.var("considered"),a.var("current")
local eligible,selected=a.var("eligible"),a.var("selected")

local function candidates(spec)
    local candidate=a.var("candidate")
    local pool=spec.bindings
    if type(pool)=="function" then pool=pool(current) end
    local fresh=a.distinct_options(considered,pool)
    local live=a.filter(fresh,"candidate",a.live(candidate))
    return a.filter(live,"candidate",spec.applies(candidate,current))
end

local function construct(name,spec)
    local chooser=spec.chooser
    if type(chooser)=="function" then chooser=chooser(current) end
    local choose=a.choose(name..".order",chooser,eligible)
    local matches=candidates(spec)
    local pass={
        a.let("selected",a.nth(eligible,1)),
        a.when(a.lt(1,a.count(eligible)),{a.assign("selected",choose)}),
        a.assign("considered",a.append(considered,selected)),
        a.assign("current",spec.decide(selected,current)),
        a.assign("eligible",matches),
    }
    local more=a.lt(0,a.count(eligible))
    local steps={
        a.let("current",spec.initial),
        a.let("considered",a.empty()),
        a.let("eligible",matches),
        a.when(more,{a.exclusive({a.stabilize(spec.limit or 65536,pass,more)})}),
    }
    return D.procedure(name,spec.params,steps,spec.result,current)
end
return require("lua.authoring.arguments").call("S.replacement",construct)
