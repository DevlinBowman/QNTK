-- Lower an ordered permission into pure selection and a separate charge settlement. A selection references
-- the exact decision that captured its binding, even when multiple checks use the same site.
local unpackValues=table.unpack or rawget(_G,"unpack")
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard.watch")
local insert=require("lua.standard.rulebook.precedence")
local Symbol=require("lua.symbol")
local P={}

-- A pure reservation records exactly which grant each requirement selected. Commit spends only after all checks.
function P.reserve(reference,key,args,settle)
    local site=Symbol.name(reference,"Permission")
    local inputs={unpackValues(args)}
    inputs[#inputs+1]=a.var("reservations")
    local selection=a.var(key)
    local cost=a.event_arg(site..".selected",selection,"cost")
    settle[#settle+1]=a.invoke(site..".use",selection)
    local reserve=a.each(cost,"charge",{a.assign("reservations",a.append(a.var("reservations"),a.var("charge")))})
    return a.invoke(reference,unpackValues(inputs)),a.negate(a.eq(selection,a.opening())),reserve
end

local function available()
    local item=a.var("candidate")
    local used=a.filter(a.arg("reserved"),"spent",a.eq(item,a.var("spent")))
    local uses=a.get(item,"uses")
    return a.either(a.eq(uses,0),a.lt(a.count(used),uses))
end

local function consider(site,grant,args)
    local answer=a.invoke(grant.name,unpackValues(args))
    local steps={}
    local cost=a.empty()
    if grant.limited then
        steps[1]=a.let("matches",a.filter(answer,"candidate",available()))
        answer=a.lt(0,a.count(a.var("matches")))
        cost=a.take(a.var("matches"),1)
    end
    local select=a.invoke(site..".selected",a.history(grant.name),cost)
    steps[#steps+1]=a.when(answer,{a.assign("choice",select)})
    if grant.suppress~=nil then steps={a.when(a.negate(grant.suppress),steps)} end
    return a.when(a.eq(a.var("choice"),a.opening()),steps)
end

local function compile(site,params,ordered,owner)
    local args={}
    for i,key in ipairs(D.parameters(params)) do
        assert(key~="reserved","reserved is an internal permission parameter")
        args[i]=a.arg(key)
    end
    local body={a.let("choice",a.opening())}
    local limited=false
    for _,grant in ipairs(ordered) do
        body[#body+1]=consider(site,grant,args)
        limited=limited or grant.limited
    end
    body[#body+1]=a.finish(a.var("choice"))
    local read={kind="query",name=site,params=params.." reserved:list",result="event",
        permission=ordered,inputs=params,body=body,declaration=owner}
    local spend={}
    if limited then
        local cost=a.event_arg(site..".selected",a.arg("selection"),"cost")
        spend[1]=a.each(cost,"binding",W.consume(a.var("binding")))
    end
    local use=D.procedure(site..".use","selection:event",spend)
    use.declaration=owner
    return read,use
end

function P.declare(permission,params)
    local site=Symbol.name(permission,"Permission")
    local selected=D.query(site..".selected","source:event cost:list","event",a.anchor())
    if Symbol.is(permission) then selected.declaration=permission end
    local read,use=compile(site,params or "",{},selected.declaration)
    return {definitions={selected,read,use}}
end

local function add_grant(def,grants,key,spec)
    local name=def.name..".grant."..key
    local limited=spec.bindings~=nil
    assert(limited~=(spec.where~=nil),"supply either where or bindings for "..name)
    local rule=D.query(name,def.inputs,limited and "list" or "bool",limited and spec.bindings or spec.where)
    rule.declaration=def.declaration
    insert(grants,{name=name,priority=spec.priority,limited=limited,suppress=spec.suppress})
    return rule
end

function P.extend(book,permission,specs)
    local site=Symbol.name(permission,"Permission")
    local output=D.compose(book)
    local defs=output.definitions
    local index,use
    for i,def in ipairs(defs) do
        if def.name==site then index=i end
        if def.name==site..".use" then use=i end
    end
    assert(index,"unknown permission "..site)
    local def=defs[index]
    assert(def.permission and use,"closed decision "..site)
    if Symbol.is(permission) then assert(def.declaration==permission,"foreign permission "..site) end
    local grants,keys={},{}
    for i,grant in ipairs(def.permission) do grants[i]=grant end
    for key in pairs(specs) do keys[#keys+1]=key end
    table.sort(keys)
    for _,key in ipairs(keys) do defs[#defs+1]=add_grant(def,grants,key,specs[key]) end
    defs[index],defs[use]=compile(site,def.inputs,grants,def.declaration)
    return output
end

-- Read committed selections through their exact use events. An expired binding remains
-- inspectable at the selection point, even after another action has used the same site.
function P.explain(session,event,permission)
    local site=Symbol.name(permission,"Permission")
    assert(session:defines(permission),"unknown permission "..site)
    local c=session:context(event)
    assert(c.action~=0 and c.action_finish~=0,"expected a completed action")
    local result={}
    for _,use in ipairs(session:outcomes(c.action_finish,site..".use")) do
        local selection=session:inputsAt(use).selection
        local chosen=session:occurrence(selection,site..".selected").inputs
        local grant=session:occurrence(chosen.source)
        local item=chosen.cost[1]
        local row={grant=grant.name,source=chosen.source,selection=selection,use=use,binding=item}
        if item then
            for _,key in ipairs({"holder","boundAt","untilScope","uses","subject"}) do
                row[key]=session:at(selection,item,key)
            end
            row.provider=session:at(selection,item,"source")
        end
        result[#result+1]=row
    end
    return result
end
return P
