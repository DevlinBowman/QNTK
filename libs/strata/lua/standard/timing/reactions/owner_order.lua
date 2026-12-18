-- Freeze the ordering authority separately from each binding's source and
-- execution controller. No capture is published until every owner has answered.
local a=require("lua.author")
local C=require("lua.standard.collections")
local pool,order=a.var("eligible"),a.var("ownerOrder")
local owners,players=a.var("orderingOwners"),a.var("participants")

local function orderGroup(prompt)
    local player=a.var("orderingPlayer")
    local steps,ordered=C.select(prompt,player,a.var("owned"))
    steps[#steps+1]=a.assign("ownerOrder",a.union(order,ordered))
    return a.each(players,"orderingPlayer",{
        a.let("owned",a.select_by(pool,owners,player)),
        a.when(a.lt(0,a.count(a.var("owned"))),steps),
    })
end

local function publish(spec,deliver)
    local i=a.var("ordinal")
    local function reorder(name)
        return a.assign(name,a.align(pool,a.var(name),order))
    end
    local function read(name) return a.nth(a.var(name),i) end
    local steps=deliver(spec,read("sources"),read("controllers"),read("orderingOwners"))
    steps[#steps+1]=a.assign("ordinal",a.add(i,1))
    return a.when(true,{
        a.when(a.negate(a.eq(pool,order)),{
            reorder("sources"),reorder("controllers"),reorder("orderingOwners"),
        }),
        a.let("ordinal",1),a.each(order,"selected",steps),
    })
end

return function(spec,subject,deliver,prompt)
    local item=a.var("bindingForOrder")
    local source=spec.source and spec.source(item) or subject
    local function map(value) return a.map_refs(pool,"bindingForOrder",value) end
    return {
        a.let("participants",a.unique(spec.owners)),
        a.let("orderingOwners",map(spec.owner(item,source))),
        a.guard(C.subset(owners,players),"ordering owner outside roster"),
        a.let("sources",map(source)),
        a.let("controllers",map(spec.controller(subject,item,source))),
        a.let("ownerOrder",pool),
        a.when(a.lt(1,a.count(pool)),{
            a.assign("ownerOrder",a.empty()),orderGroup(prompt),
        }),
        publish(spec,deliver),
    }
end
