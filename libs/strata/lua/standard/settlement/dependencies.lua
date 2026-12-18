-- Follow reads from the tested subject through the installed query bodies.
-- A path records the reference fields leading to the field that was read.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.symbol")
local linking=require("lua.standard.composition.linking")
local quantity=require("lua.standard.state.quantity")
local sequence=require("lua.sequence")
local M={}
-- The referenced query may be supplied by an outer composition. Missing
-- programs are rejected at admission, after the providers have been linked.
local unresolved={}
-- These operators select a population. A changed row alone cannot tell
-- us which old and new subjects the game intends to reconsider.
local population={lookup_pair=true,owners=true,assigned=true,unique_by=true}
local inverse={lookup=true,has_value=true}
local lifetime={live=true,exists=true}

local function append(path,key)
    local result={unpack(path)}
    result[#result+1]=key
    return result
end

-- Converting a reference to an ID preserves its path. The reverse lookup
-- must use the field's original key type, even across a query parameter.
local function liveness(plan,paths,node,queries)
    local path=paths[node.inputs[1]]
    if path==unresolved then return end
    if not path then return plan.opaque(node.op) end
    if #path==0 then return end -- The subject itself is already filtered for liveness.
    local identity=node.op=="exists" and not plan.converted[path]
    plan.add(path,queries,node.op,identity)
end

local function trace(plan,steps,args,queries)
    local paths={[plan.subject]={}}
    local returned
    local function call(node)
        local def=plan.defs[S.name(node.name)]
        if not def then return unresolved end
        if def.kind~="query" then return end
        if S.is(node.name) and def.declaration and node.name~=def.declaration then
            error("foreign declaration "..node.name.id)
        end
        if plan.visiting[def] then return end
        local inputs={}
        for i,key in ipairs(D.parameters(def.params)) do inputs[key]=paths[node.inputs[i]] end
        plan.visiting[def]=true
        local result=trace(plan,def.body,inputs,append(queries,def.declaration or def.name))
        plan.visiting[def]=nil
        return result
    end
    a.visit(steps,function(node)
        if node.op=="arg" then paths[node]=args[node.name]
        elseif node.op=="get" or node.op=="has_member" then
            local parent=paths[node.inputs[1]]
            if parent==unresolved then paths[node]=unresolved
            elseif parent then
                paths[node]=append(parent,node.name)
                plan.add(paths[node],queries,node.op)
            else
                plan.opaque(S.name(node.name))
            end
        elseif node.op=="id" then
            local path=paths[node.inputs[1]]
            paths[node]=path
            if path then plan.converted[path]=true end
        elseif lifetime[node.op] then liveness(plan,paths,node,queries)
        elseif inverse[node.op] then
            local key=paths[node.inputs[1]]
            if key==unresolved then return end
            if key and #key==0 then plan.add({node.name},queries,node.op)
            else plan.opaque(S.name(node.name)) end
        elseif population[node.op] then plan.opaque(S.name(node.name))
        elseif node.op=="call" then paths[node]=call(node)
        elseif node.op=="return" and #steps==1 then returned=paths[node.inputs[1]] end
    end)
    return returned
end

-- Reverse each link from the changed endpoint. Relinks have their own
-- shorter read paths, so a departed provider reaches only current consumers.
local function consumers(path,last,items,identity)
    for i=last,1,-1 do
        local key="changed.provider."..i
        local value=a.var(key)
        if identity and i==last then value=a.id(value) end
        items=a.flat_refs(items,key,a.lookup(path[i],value),"distinct")
    end
    return items
end

local function changed(read)
    local path=read.fields
    if lifetime[read.operation] then
        return consumers(path,#path,a.var("retired"),read.identity)
    end
    local items=a.changed(path[#path],a.arg("since"))
    if inverse[read.operation] then
        local key="changed.member"
        local member,since=a.var(key),a.arg("since")
        -- Departures remove old links and creations insert default links
        -- even without a field write. Only final assignments survive.
        local prior=a.union(a.filter(items,key,a.existed(since,member)),a.var("retired"))
        local after=a.union(items,a.var("created"))
        return a.union(a.map_refs(prior,key,a.at(since,member,path[1])),
            a.map_refs(after,key,a.get(member,path[1])))
    end
    return consumers(path,#path-1,items)
end

local function collect(defs,predicate,subject,explicit,opaque)
    local paths,watch,fields,seen,reads={},{},{},{},{}
    local function add(path,queries,operation,identity)
        local names={}
        for i,field in ipairs(path) do names[i]=S.name(field) end
        local role=lifetime[operation] and "lifetime" or inverse[operation] and "members" or "subject"
        local key=role..":"..table.concat(names,"\0")
        local read={fields=path,queries=queries,operation=operation,identity=identity}
        if queries then reads[#reads+1]=read end
        if seen[key] then return end
        seen[key]=true
        paths[#paths+1]=read
        local field=names[#names]
        if not fields[field] then watch[#watch+1]=field end
        fields[field]=true
    end
    trace({defs=defs,subject=subject,add=add,visiting={},converted={},opaque=opaque},{predicate},{},{})
    for _,field in ipairs(explicit) do add({field}) end
    return paths,watch,reads
end

local function declared(spec)
    local fields={}
    local function add(items)
        for _,field in ipairs(sequence(items or {},"settlement dependencies")) do
            fields[#fields+1]=S.name(quantity.field(field),"Field")
        end
    end
    local test=spec.consequence.when
    if S.is(test,"Query") then add(test.watch) end
    add(spec.watch)
    return fields
end

-- Share each required lifetime query across all resolved read paths.
local function query(name,paths)
    local body,items,created,retired={},a.empty(),false,false
    for _,read in ipairs(paths) do
        if inverse[read.operation] then created=true end
        if lifetime[read.operation] then retired=true end
        items=a.union(items,changed(read))
    end
    if retired or created then body[#body+1]=a.let("retired",a.retired_since(a.arg("since"))) end
    if created then body[#body+1]=a.let("created",a.created_since(a.arg("since"))) end
    body[#body+1]=a.finish(items)
    return {kind="query",name=name..".changes",params="since:event",result="list",body=body}
end

function M.query(name,predicate,subject,spec)
    local explicit=declared(spec)
    local function opaque(field)
        assert(spec.affected,name.." cannot infer subjects for "..field..", supply affected(since,due)")
    end
    return linking.linked(query(name,{}),function(defs,records)
        local paths,watch,reads=collect(defs,predicate,subject,explicit,opaque)
        local row={}
        for key,value in pairs(records.Settlement[name]) do row[key]=value end
        row.watch,row.reads=watch,reads
        records.Settlement[name]=row
        return query(name,paths)
    end)
end

return M
