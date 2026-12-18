-- Fold grants in authored layer order and then registration order. Queries and amendments never spend a grant.
local sequence=require("lua.sequence")
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard.watch")
local M={}
local operations={add=a.add,multiply=a.mul,min=a.min,max=a.max,set=function(_,value) return value end}
local item,current=a.var("modifier"),a.var("current")

local function transform(layer,target)
    local value=layer.value and layer.value(item,current,target) or a.get(item,"strength")
    if layer.operation=="include" then
        return a.when(a.negate(a.contains(current,value)),{a.assign("current",a.append(current,value))})
    end
    local op=assert(operations[layer.operation],"unknown modifier operation")
    return a.assign("current",op(current,value))
end

local function pool(layer,target)
    if layer.bindings then
        assert(not layer.kind and not layer.consume,"custom candidates must be standing contributions")
        return layer.bindings(target)
    end
    return W.match(assert(layer.kind,"missing modifier kind"),target,"grant")
end

local function contribution(matches,steps,layer,collect,step,index,target)
    local change={a.let("previous",current)}
    for _,instruction in ipairs(sequence(steps,"program steps")) do change[#change+1]=instruction end
    local previous=a.var("previous")
    local include=a.negate(a.eq(current,previous))
    if step then
        local evidence=a.invoke(step,index,a.id(item),previous,current)
        change[#change+1]=a.when(include,{a.discard(evidence)})
    end
    if collect=="claims" then
        include=layer.claim(item,a.var("layerStart"),previous,current,target)
        if layer.where then include=a.and_then(layer.where(item,previous,target),include) end
        include=a.and_then(a.lt(0,a.get(item,"uses")),include)
    end
    local bindings=a.scan(matches,"modifier","current",change,include)
    return a.assign(collect,a.union(a.var(collect),bindings))
end

local function fold(target,base,layers,spend,explain,step)
    local body={a.let("current",base)}
    if explain then body[#body+1]=a.let(explain,a.empty()) end
    for index,layer in ipairs(layers) do
        local steps={transform(layer,target)}
        if layer.consume then
            assert(spend,"consumption requires a procedure")
            for _,step in ipairs(W.consume(item)) do table.insert(steps,step) end
        end
        if layer.where then steps={a.when(layer.where(item,current,target),steps)} end
        local matches=pool(layer,target)
        if layer.distinctBy then matches=a.unique_by(matches,layer.distinctBy) end
        if explain=="claims" and layer.claim then
            body[#body+1]=a.when(true,{
                a.let("layerStart",current),contribution(matches,steps,layer,explain,nil,index,target),
            })
        elseif explain=="contributors" then
            body[#body+1]=contribution(matches,steps,layer,explain,step,index,target)
        else
            body[#body+1]=a.each(matches,"modifier",steps)
        end
    end
    return body
end

function M.query(name,params,result,target,base,layers)
    local body=fold(target,base,layers,false)
    body[#body+1]=a.finish(current)
    return {kind="query",name=name,params=params,result=result,body=body}
end

-- Apply the same ordered predicates to projection and attribution. Request
-- contributor identities separately so a price check only evaluates the value.
function M.define(name,spec)
    local params,result=spec.params or "",spec.result or "int"
    local target,layers=assert(spec.target),assert(spec.layers)
    local defs={M.query(name,params,result,target,spec.base,layers)}
    local meta={value=name}
    if result=="int" then
        meta.change=name..".change"
        local fields="layer:int binding:id before:int after:int"
        defs[#defs+1]=D.query(meta.change,fields,"int",a.arg("after"))
    end
    local function trace(key,step)
        local body=fold(target,spec.base,layers,false,key,step)
        body[#body+1]=a.finish(a.var(key))
        meta[key]=name.."."..key
        defs[#defs+1]={kind="query",name=meta[key],params=params,result="list",body=body}
    end
    trace("contributors",meta.change)
    for _,layer in ipairs(layers) do
        if layer.claim then trace("claims") break end
    end
    local function quote(...)
        local value,contributors=a.invoke(name,...),a.invoke(meta.contributors,...)
        contributors.change=meta.change
        if meta.claims then return value,contributors,a.invoke(meta.claims,...) end
        return value,contributors
    end
    local function inspect(session,actor,args,explain)
        local value=session:query(actor,meta.value,args)
        if not explain then return value end
        local contributors=session:query_items(actor,meta.contributors,args)
        local claims=meta.claims and session:query_items(actor,meta.claims,args) or {}
        return value,contributors,claims
    end
    return {definitions=defs,records={Modifier={[name]=meta}},quote=quote,inspect=inspect}
end

function M.procedure(name,params,result,target,base,layers)
    return D.procedure(name,params,fold(target,base,layers,true),result,current)
end

function M.amend(name,event,key,target,layers)
    local steps=fold(target,a.arg(key),layers,false)
    steps[#steps+1]=a.amend(key,current)
    return D.rule("before",name,event,steps)
end
return require("lua.authoring.arguments").exports("S.Modifiers.",M)
