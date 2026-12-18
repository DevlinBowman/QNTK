-- Project reachable material cells one step at a time. A rulebook can
-- replace ordinary clearance with its own directed crossing predicate.
local a=require("lua.author")
local S=require("lua.symbol")
local origin,steps=a.arg("origin"),a.arg("steps")
local current,nextCell=a.var("current"),a.var("candidate")
local visited,frontier,reached=a.var("visited"),a.var("frontier"),a.var("reached")

local function expand(zone,enter)
    local allowed
    if enter then allowed=enter(origin,current,nextCell)
    else allowed=zone.unoccupied(nextCell) end
    return {
        a.let("next",a.empty()),
        a.each(frontier,"current",{
            a.each(zone.neighbors(current),"candidate",{
                a.when(a.negate(a.contains(visited,nextCell)),{
                    a.when(allowed,{
                        a.assign("visited",a.append(visited,nextCell)),
                        a.assign("next",a.append(a.var("next"),nextCell)),
                    }),
                }),
            }),
        }),
        a.assign("frontier",a.var("next")),
        a.assign("reached",a.union(reached,frontier)),
    }
end

local function construct(name,spec)
    local zone=spec.zone
    assert(S.is(zone,"Zone") and zone.cell,"expected a material grid zone")
    local start=zone.cellsAt(a.get(origin,zone.x),a.get(origin,zone.y))
    local budget=a.min(steps,a.count(zone.cells()))
    local body={
        a.let("reached",a.empty()),
        a.when(a.both(zone.located(origin),a.lt(0,steps)),{
            a.let("visited",start),a.let("frontier",visited),
            a.times(budget,{a.when(a.lt(0,a.count(frontier)),expand(zone,spec.enter))}),
        }),
        a.finish(reached),
    }
    local query=S.define("Query",name,{params="origin:ref steps:int",returns="list",result=zone.cell})
    local definition={kind="query",name=name,declaration=query,params=query.params,result="list",body=body}
    local record={zone=zone.name,query=name,entry=spec.enter and "custom" or zone.unoccupied.name}
    return {definitions={definition},records={Traversal={[name]=record}},reachable=query}
end
return require("lua.authoring.arguments").call("S.Space.traversal",construct)
