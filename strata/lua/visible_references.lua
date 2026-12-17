-- Issue references in visibility order within one bound endpoint. Only the current
-- request authorizes an inverse lookup. Preview allocations never enter the live map.
local query=require("lua.query_result")
local symbol=require("lua.symbol")
local M={}
local serial=0

function M.new(public)
    serial=serial+1
    return {scope="v"..serial.."/",public=public or {},active={},next=0}
end

function M.frame(state,preview)
    local current,previous={},state.active
    local nextId=state.next
    if not preview then state.active,state.exposed=current,0 end
    return function(id,kind)
        if id==nil then return end
        if not kind and state.public[id] then return state.public[id] end
        local key=(kind or "entity").."/"..id
        if current[key] then return current[key] end
        local visible=previous[key]
        if not visible then
            nextId=nextId+1
            visible=state.scope..(preview and "preview/" or "ref/")..nextId
            if not preview then state.next=nextId end
        end
        -- Reactivating a previous reference also changes preview translation.
        if not preview then state.exposed=state.exposed+1 end
        current[key]=visible
        return visible
    end
end

local function fields(row,names,ref)
    for _,field in ipairs(names or {}) do
        if type(field)=="table" then row[field.key]=ref(row[field.key],field.kind)
        else row[field]=ref(row[field]) end
    end
end

-- Resolve types once at bind time from the same native catalog used by the queries.
function M.projection(session,items)
    local projection={}
    for i,item in ipairs(items) do
        local entry={}
        for k,v in pairs(item) do entry[k]=v end
        if item.query and not item.fields and not item.describe then
            entry.scalar,entry.query=item.query,nil
        end
        if entry.scalar or entry.field then
            if entry.scalar then entry.scalar=session.signatures:program(entry.scalar)
            else entry.field=symbol.name(entry.field,"Field") end
            local name=entry.scalar or entry.field
            entry.key=entry.key or name
            entry.kind=session:projection_kind(name,entry.scalar)
            entry.list=query.collection(entry.kind)
        elseif entry.query then
            entry.query=session.signatures:program(entry.query)
            entry.key=entry.key or entry.query
            assert(session:projection_kind(entry.query,true)=="list","member fields require an entity list")
            entry.types,entry.fields={},{}
            for j,field in ipairs(item.fields or {}) do
                local key=symbol.name(field,"Field")
                entry.fields[j]=key
                entry.types[key]=session:projection_kind(key)
            end
        end
        projection[i]=entry
    end
    return projection
end

local function translate(value,kind,ref)
    if kind=="entity" then
        if value==0 then return nil end
        return ref(value)
    end
    if kind=="event" then return ref(value,"work") end
    if query.collection(kind) and value then
        for i,id in ipairs(value) do value[i]=ref(id,kind=="event_list" and "work" or nil) end
    end
    return value
end

function M.view(data,projection,ref)
    for _,item in ipairs(projection) do
        local value=data[item.key]
        if item.publish then item.publish(value,ref)
        elseif item.query then
            for _,row in ipairs(value) do
                row.id=ref(row.id)
                for _,key in ipairs(item.fields) do row[key]=translate(row[key],item.types[key],ref) end
            end
        else data[item.key]=translate(value,item.kind,ref) end
    end
    return data
end

function M.data(candidate,data,ref)
    if candidate.reference then return ref(data) end
    fields(data,candidate.references,ref)
    return data
end

function M.request(ctx,request,describe,copy)
    request.event=nil -- The trusted request anchor stays inside the host.
    request.id=ctx.prefix.."/answer"
    request.work=ctx.surface.requestWork and ctx.ref(request.work,"work") or nil
    local surface=ctx.surface
    if surface.requestContext then
        local context=surface.requestContext(ctx.session,ctx.actor,ctx.offer)
        if context then
            request.context=copy(context)
            fields(request.context,surface.contextReferences,ctx.ref)
        end
    end
    ctx.answers={}
    if not request.choices then return end
    if ctx.surface.describe and not request.kind then request.details={} end
    for i,id in ipairs(request.choices) do
        local visible=ctx.ref(id,request.kind=="event" and "work" or nil)
        ctx.answers[visible]=id
        request.choices[i]=visible
        if request.details then
            local detail=describe(ctx.session,ctx.actor,id,ctx.surface.describe)
            if detail and ctx.surface.requestReferences then fields(detail,ctx.surface.requestReferences,ctx.ref) end
            request.details[visible]=detail
        end
    end
end
return M
