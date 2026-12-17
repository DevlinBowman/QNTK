-- Compile scope crossings from the legal predecessors of each destination.
-- Closing facts cite their own opening even on an edge that restarts a scope.
local a=require("lua.author")
local D=require("lua.standard.definition")
local V={}
local previous=a.var("previous")

-- Stage labels can repeat. Supply the actual published opening to every
-- consumer, including a pass cycle that spans several stages of one scope.
function V.beats(spec,rows,scopes,defs,stages)
    local name=spec.name
    local current=name..".boundary"
    for _,item in ipairs(stages) do
        local key,stage=item.name,rows[item.name]
        stage.visit=name..".visit."..key
        defs[#defs+1]=D.guarded_query(stage.visit,"","event",
            a.invoke(name..".is."..key),a.invoke(current),a.opening())
    end
    return function(key)
        local node=key and (scopes[key] or rows[key])
        assert(key==nil or node,"expected a clock stage or scope")
        local query=node and node.visit or current
        return {clock=name,subject=spec.subject,key=key,query=query,boundary=a.invoke(query)}
    end
end

function V.define(name,prefix,layout,defs)
    local scopes={}
    for _,key in ipairs(layout.order) do
        if layout.depth[key] then
            local scope={entered=prefix..key..".entered",exited=prefix..key..".exited",
                visit=name..".visit."..key,family=name..".in."..key}
            scopes[key]=scope
            local signature="from:int to:int previous:event"
            defs[#defs+1]=D.fact(scope.entered,signature)
            defs[#defs+1]=D.fact(scope.exited,signature.." opening:event")
            local here=a.invoke(scope.family)
            local published=a.negate(a.eq(a.invoke(name..".boundary"),a.opening()))
            defs[#defs+1]=D.guarded_query(scope.visit,"","event",
                a.both(here,published),a.history(scope.entered),a.opening())
        end
    end
    return scopes
end

local function difference(layout,stage,source)
    local old=layout.index[source].path
    local new=stage.path
    local i=1
    while i<#old and i<#new and old[i]==new[i] and new[i]~=stage.restart do i=i+1 end
    return i,old
end

-- A destination may be reached from several branches. Compile each possible
-- crossing once and select by the old stage code during execution.
local function changes(layout,stage)
    local leaves,enters={},{}
    for _,source in ipairs(stage.from) do
        local first,old=difference(layout,stage,source)
        for i=first,#old-1 do leaves[old[i]]=true end
        for i=first,#stage.path-1 do enters[stage.path[i]]=true end
    end
    local exits={}
    for key in pairs(leaves) do exits[#exits+1]=key end
    table.sort(exits,function(x,y)
        if layout.depth[x]==layout.depth[y] then return x<y end
        return layout.depth[x]>layout.depth[y]
    end)
    return exits,enters
end

function V.publish(layout,scopes,stage,signal)
    local destination=stage.code
    local steps={}
    local exits,enters=changes(layout,stage)
    for _,key in ipairs(exits) do
        local scope=scopes[key]
        steps[#steps+1]=a.when(a.routed(scope.family,previous),{
            a.emit(scope.exited,previous,destination,a.anchor(),a.history(scope.entered)),
        })
    end
    local restarting=false
    for i=1,#stage.path-1 do
        local key=stage.path[i]
        restarting=restarting or key==stage.restart
        if enters[key] then
            local scope=scopes[key]
            local entering=restarting or a.negate(a.routed(scope.family,previous))
            steps[#steps+1]=a.when(entering,{a.emit(scope.entered,previous,destination,a.anchor())})
        end
    end
    local arrival=a.emit(signal,previous,destination,a.anchor())
    if #steps==0 then return arrival end
    steps[#steps+1]=arrival
    return a.together(steps)
end

return V
