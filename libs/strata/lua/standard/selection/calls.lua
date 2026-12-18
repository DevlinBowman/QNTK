-- Link resolution choices directly from the author's declaration. Keep
-- candidate selection separate from the prompt's authority and lifetime.
local prompts=require("lua.standard.selection.prompts")
local a=require("lua.author")
local D=require("lua.standard.definition")
local Symbol=require("lua.symbol")
local M={}

local function operation(selector,info)
    if info.queryOnly then return "Candidates."..selector.name..(info.source and ".from" or "") end
    assert(type(info.prompt)=="string" and info.prompt:match("^[%w_]+$"),"invalid Select")
    local suffix=info.source and ".from" or ""
    if info.many then suffix=suffix..".many" end
    if info.exact then suffix=suffix..".exact" end
    if info.mode then suffix=suffix.."."..info.mode end
    if info.order=="source" then suffix=suffix..".source" end
    return "Select."..selector.name.."."..info.prompt..suffix
end

local function projected(selector)
    while selector.from do selector=selector.from end
    for _,branch in ipairs(selector.any or {}) do
        if projected(branch) then return true end
    end
    return selector.pattern~=nil
end

local function request(selector,prompt,spec,queryOnly)
    assert(Symbol.is(selector,"Selector"),"expected a Selector")
    spec=spec or {}
    local args={}
    local info={selector=selector,queryOnly=queryOnly,prompt=prompt,mode=spec.mode,order=spec.order}
    if spec.count~=nil then
        assert(spec.minimum==nil and spec.maximum==nil,"choose a range or an exact count")
        info.exact=true
    end
    if selector.work then
        assert(not spec.mode or (not queryOnly and spec.mode=="all"),"invalid pending selection mode")
        assert(not spec.order and not info.exact,"expected one pending occurrence")
        assert(not spec.minimum and not spec.maximum,"expected one pending occurrence")
        if selector.pending then
            local allowed={source=true,mode=true}
            for _,key in ipairs(selector.pending.filters.keys) do allowed[key]=true end
            for field in pairs(spec) do
                assert(allowed[field],"unexpected pending filter "..field)
            end
        end
        for i,key in ipairs(D.parameters(selector.params)) do
            local value=spec[key]
            if value==nil and selector.pending then value=0 end
            assert(value~=nil,"missing selection argument "..key)
            args[i]=value
        end
    elseif selector.contextual then
        args[1]=spec.origin or a.arg("origin")
        if spec.origin==nil then
            info.defaults={source=spec.source,minimum=spec.minimum,maximum=spec.maximum,count=spec.count}
        end
    end
    if spec.source then
        assert(selector.work or projected(selector),"selector has no source")
        assert(not selector.pending or selector.pending.source,"pending selector has no source")
        info.source=true
        args[#args+1]=spec.source
    end
    if spec.minimum~=nil or spec.maximum~=nil then
        assert(spec.minimum~=nil and spec.maximum~=nil,"expected selection bounds")
        info.many=true
        args[#args+1],args[#args+2]=spec.minimum,spec.maximum
    end
    if info.exact then args[#args+1]=spec.count end
    local call=a.invoke(operation(selector,info),unpack(args))
    call.selection=info
    return call
end

function M.from(selector,prompt,spec)
    return request(selector,prompt,spec)
end

function M.workItems(selector,spec)
    return request(selector,nil,spec,true)
end

-- Supply a default viewpoint without mutating a shared expression.
function M.contextualize(call,context)
    local info=call.selection
    if not context or not info.defaults then return call end
    local defaults=info.defaults
    local spec={origin=context.origin,source=defaults.source,minimum=defaults.minimum,maximum=defaults.maximum}
    spec.mode,spec.order,spec.count=info.mode,info.order,defaults.count
    if not spec.source and projected(info.selector) then spec.source=context.source end
    return M.from(info.selector,info.prompt,spec)
end

function M.link(graph,owner,call,site)
    local info=assert(call.selection)
    if info.kind then return prompts.link(graph,owner,call,site) end
    local key=info.selector
    if Symbol.is(key,"Selector") then
        if not graph.restrictedSelectors then graph:declare(key) end
        assert(graph.selectors[key.name]==key,"foreign selector "..key.name)
        key=key.name
    end
    local selector=graph.selectors[key]
    assert(Symbol.is(selector,"Selector"),"unknown target selector "..tostring(info.selector))
    assert(call.name==operation(selector,info),"inconsistent Select")
    graph:use(owner,site,selector,{phase="resolution",input=info.prompt})
    local linked={selector=key,prompt=info.prompt,queryOnly=info.queryOnly,many=info.many,source=info.source}
    linked.mode,linked.order,linked.exact=info.mode,info.order,info.exact
    graph.selections[call.name]=linked
    return linked
end

local pending=require("lua.standard.selection.pending")

local function configure(selector,call,policy)
    local spec={mode=call.mode,order=call.order,public=policy.public}
    if call.mode~="sample" then
        spec.prompt,spec.chooser,spec.forced=call.prompt,policy.chooser or a.controller(),policy.forced
    end
    if selector.work then
        spec.kind,spec.order,spec.params="work",policy.order,selector.params or ""
        local args={}
        for _,key in ipairs(D.parameters(spec.params)) do args[key]=a.arg(key) end
        if call.source then
            spec.params=spec.params.." source:ref"
            args.source=a.arg("source")
        end
        if selector.pending then
            spec.matches=function(item) return pending.matches(selector,item,spec.chooser,args,args.source) end
            spec.onSelected=function(work,item) return {pending.publish(selector,work,item)} end
        else
            spec.matches=function(item) return policy.matches(selector,item,spec.chooser,args) end
            spec.onSelected=policy.onWork
        end
    else
        spec.params=selector.contextual and "origin:ref" or ""
        local items=policy.items or require("lua.standard.selection.filter").candidates
        if call.source then spec.params=spec.params.." source:ref" end
        spec.items=items(selector,a.arg("origin"),call.source and a.arg("source") or nil)
        if call.exact then
            spec.params=spec.params.." count:int"
            spec.count=a.arg("count")
        elseif call.many then
            spec.params=spec.params.." minimum:int maximum:int"
            spec.minimum,spec.maximum=a.arg("minimum"),a.arg("maximum")
        end
    end
    return spec
end

function M.compile(graph,policy)
    policy=policy or {}
    local names,parts={},{}
    for name in pairs(graph.selections) do names[#names+1]=name end
    table.sort(names)
    for _,name in ipairs(names) do
        local call=graph.selections[name]
        if call.kind then
            parts[#parts+1]=prompts.compile(call,policy)
        else
            local spec=configure(graph.selectors[call.selector],call,policy)
            if call.queryOnly then
                local items=require("lua.standard.selection.work").items(spec)
                local query=D.query(name,spec.params,"event_list",items)
                parts[#parts+1]={definitions={D.expose(query,policy.public)}}
            else
                parts[#parts+1]=require("lua.standard.selection").define(name,spec)
            end
        end
    end
    local filters=require("lua.standard.selection.filter").library(graph.selectors,policy.public)
    return D.compose(filters,unpack(parts))
end

return M
