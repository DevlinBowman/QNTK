-- Compile a declared transition graph into checked procedures and typed occurrences.
-- The stage field is the sole live cursor. Its opening and destination snapshots use ordinary events.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Layout=require("lua.standard.time.clock.layout")
local Continuation=require("lua.standard.time.clock.continuation")
local Visits=require("lua.standard.time.clock.visits")
local stages=require("lua.standard.time.clock.stages")
local Clock={}

local function edge(spec,stage,codes,current,publish,enter)
    local allowed=false
    for _,source in ipairs(stage.selectors or stage.from) do
        local code=codes[source]
        local test=code and a.eq(current,code) or a.invoke(spec.name..".in."..source)
        allowed=a.either(allowed,test)
    end
    local lock=spec.name..".transitioning"
    local body={
        a.guard(a.negate(a.get(spec.subject,lock)),"clock transition in progress"),
        a.guard(allowed,spec.name..".illegal."..stage.name),
        a.let("previous",current),
        a.set(spec.subject,spec.field,stage.code),
        a.set(spec.subject,spec.name..".transition",a.anchor()),
    }
    if stage.enter then
        body[#body+1]=a.set(spec.subject,lock,true)
        for _,step in ipairs(stage.enter) do body[#body+1]=step end
        body[#body+1]=a.set(spec.subject,lock,false)
    end
    body[#body+1]=publish
    return D.procedure(enter,"",body)
end

-- Entry actions can pause after the cursor changes but before publication.
-- During that gap the latest signal with this name belongs to a previous visit.
local function boundary(spec,family,current)
    local event=a.var("boundary")
    local moved=a.earlier(event,a.get(spec.subject,spec.name..".transition"))
    return {kind="query",name=family,params="",result="event",body={
        a.let("boundary",a.dispatch(family,current)),
        a.when(moved,{a.assign("boundary",a.opening())}),
        a.finish(event),
    }}
end

-- Route membership checks by the current stage code. Scopes and cross-cutting
-- sets use the same index for runtime rules and expose the same host metadata.
local function groups(name,layout,rows,current,defs,routes)
    local function within(key)
        assert(layout.groups[key],"unknown clock group "..tostring(key))
        return a.invoke(name..".in."..key)
    end
    for _,key in ipairs(layout.order) do
        local family=name..".in."..key
        for _,stage in ipairs(layout.groups[key]) do
            routes[#routes+1]=D.route(family,rows[stage].code,name..".is."..stage)
        end
        defs[#defs+1]=D.export(D.query(family,"","bool",a.routed(family,current)))
    end
    return within
end

function Clock.compile(spec,prefix)
    prefix=prefix or ""
    local layout=Layout.build(spec)
    local codes,used,rows={},{},{}
    local current=a.get(spec.subject,spec.field)
    for ordinal,stage in ipairs(layout.stages) do
        codes[stage.name],used[stage.code]=stage.code,{name=stage.name}
        rows[stage.name]={code=stage.code,from=stage.from or {},signal=prefix..stage.name..".beginning",
            ordinal=ordinal,path=stage.path,groups=stage.groups,restart=stage.restart,automatic=stage.automatic,released=stage.released}
    end
    local family=spec.name..".boundary"
    local routes={}
    local defs={D.export(D.query(spec.name..".stage","","int",current)),
        boundary(spec,family,current)}
    defs[#defs+1]=D.query(spec.name..".transitioning","","bool",a.get(spec.subject,spec.name..".transitioning"))
    local initial=spec.initial or layout.stages[1].name
    local fields={{spec.field,"int",assert(codes[initial],"unknown initial clock stage")},
        {spec.name..".transition","event",0},{spec.name..".transitioning","bool",false}}
    Continuation.install(spec,layout,rows,defs,routes,fields)
    local scopes=Visits.define(spec.name,prefix,layout,defs)
    for _,stage in ipairs(layout.stages) do
        local at=a.eq(current,stage.code)
        local row=rows[stage.name]
        row.at=spec.name..".is."..stage.name
        defs[#defs+1]=D.export(D.query(row.at,"","bool",at))
        local latest=family.."."..stage.name
        defs[#defs+1]=D.query(latest,"","event",a.history(rows[stage.name].signal))
        routes[#routes+1]=D.route(family,stage.code,latest)
        defs[#defs+1]=D.fact(rows[stage.name].signal,"from:int to:int previous:event")
        if stage.from then
            local publish=Visits.publish(layout,scopes,stage,rows[stage.name].signal)
            row.enter=spec.name..".enter."..stage.name
            defs[#defs+1]=edge(spec,stage,codes,current,publish,row.enter)
        end
    end
    local within=groups(spec.name,layout,rows,current,defs,routes)
    local index={}
    for code,value in pairs(used) do index[tostring(code)]=value end
    local beat=Visits.beats(spec,rows,scopes,defs,layout.stages)
    return stages({name=spec.name,subject=spec.subject,within=within,beat=beat,stages=rows,definitions=defs,routes=routes,
        scopes=scopes,fields=fields,
        expose={[spec.field]=spec.visibility},records={[spec.name]=rows,[spec.name..".index"]=index,[spec.name..".groups"]=layout.groups,[spec.name..".scopes"]=scopes}},index)
end
-- Namespace signals by default for games that compose multiple clocks.
function Clock.define(spec)
    return Clock.compile(spec,spec.name..".")
end
return require("lua.authoring.arguments").exports("S.Time.",Clock)
