-- A trusted host binds one viewer to explicitly published fields and candidate commands.
-- All submitted routes run against the same native rules used to advertise and preview them.
local inputs=require("lua.viewer_input")
local refs=require("lua.visible_references")
local function copy(value)
    if type(value) ~= "table" then return value end
    local detached = {}
    for k, v in pairs(value) do detached[k] = copy(v) end
    return detached
end

local function describe(session,actor,id,describeItem)
    local function read(field) return session:project(actor,id,field) end
    local function query(name) return session:query(actor,name,{id}) end
    return copy(describeItem(id,read,query))
end

-- Collect static fields and collection members before crossing the visibility boundary once.
local function view(session,actor,projection)
    local result,reads={},{}
    for _,item in ipairs(projection) do
        if item.project then
            result[item.key]=copy(item.project(session,actor))
        elseif item.scalar then
            result[item.key]=session:query(actor,item.scalar,item.args)
        elseif item.query then
            local rows={}
            for _,id in ipairs(session:query_items(actor,item.query,item.args or {})) do
                local row={id=id}
                if item.describe then row.details=describe(session,actor,id,item.describe) end
                for _,key in ipairs(item.fields) do
                    reads[#reads+1]={entity=id,field=key,target=row,key=key,list=item.types[key]=="list"}
                end
                rows[#rows+1]=row
            end
            result[item.key]=rows
        else
            reads[#reads+1]={entity=item.entity,field=item.field,target=result,key=item.key,list=item.list}
        end
    end
    if #reads==0 then return result end
    local values=session:project_many(actor,reads)
    for i,item in ipairs(reads) do
        local value=values[i]
        if value~=nil and item.list then value=session:items(value) end
        item.target[item.key]=value
    end
    return result
end

-- Only the trusted surface can expand a prefix. A supplied query is a cheap guard,
-- and the command still checks the actual inputs when a leaf is submitted.
local function legal(ctx,items,revision,prefix,inherited)
    local candidates=inputs.candidates(ctx.session.signatures,items)
    local options,blocked,requests,indices={},{},{},{}
    local offered={}
    for i,c in ipairs(candidates) do
        local request,attempt=inputs.advertise(ctx.surface,c,inherited)
        offered[i]=attempt
        if request then
            requests[#requests+1]=request
            indices[i]=#requests
        end
    end
    local decisions=ctx.session:probe(ctx.actor,requests,revision)
    for i,candidate in ipairs(candidates) do
        local decision=decisions[indices[i]]
        if not decision or decision.ok or decision.status=="vetoed" then
            local code=prefix.."/"..tostring(#options+1)
            ctx.routes[code]=copy(candidate)
            ctx.routes[code].offered=offered[i]
            local data=copy(candidate.data)
            if candidate.present then data=copy(candidate.present(data)) end
            local offer={route=code,name=candidate.label or candidate.command,data=refs.data(candidate,data,ctx.ref)}
            if not offered[i] and decision and decision.status=="vetoed" then
                offer.outcome=inputs.reason(ctx.surface.feedback,candidate,decision)
            end
            if offered[i] or candidate.preview==false then offer.preview=false end
            if candidate.expand then offer.more=true end
            if candidate.direct then offer.direct=true end
            if not offered[i] and candidate.reportTakeback and decision and decision.takeback then offer.takeback=true end
            options[#options+1]=offer
        elseif not offered[i] then
            local reason=inputs.reason(ctx.surface.feedback,candidate,decision)
            if reason then
                assert(type(reason)=="string","expected a public reason code")
                blocked[#blocked+1]={name=candidate.label or candidate.command,data=refs.data(candidate,copy(candidate.data),ctx.ref),reason=reason}
            end
        end
    end
    return options,ctx.surface.feedback and blocked or nil
end

local function expand(ctx,message)
    local route=ctx.routes[message.route]
    if not route or not route.expand or message.answer~=nil then return nil,"unavailable" end
    if not route.page then
        local first=ctx.references.exposed
        local candidates=route.expand()
        local options,blocked=legal(ctx,candidates,message.revision,message.route,route.offered)
        if ctx.references.exposed~=first then ctx.previews={} end
        route.page={version=1,revision=message.revision,routes=options,blocked=blocked}
    end
    return copy(route.page)
end

-- Apply game-specific presentation to the already translated public fields.
local function present(ctx,data,projection,ref)
    refs.view(data,projection,ref)
    if ctx.surface.present then ctx.surface.present(data) end
    return data
end

local function discover(ctx)
    local s = ctx.session
    local revision = s:revision()
    if ctx.snapshot and ctx.snapshot.revision==revision then return copy(ctx.snapshot) end
    local data = view(s,ctx.actor,ctx.fields)
    local candidates=ctx.surface.candidates or {}
    if type(candidates)=="function" then candidates=candidates(copy(data),ctx.actor) end
    ctx.routes={}
    ctx.previews={}
    ctx.prefix=ctx.references.scope..revision
    ctx.ref=refs.frame(ctx.references)
    present(ctx,data,ctx.fields,ctx.ref)
    local options,blocked=legal(ctx,candidates,revision,ctx.prefix)
    ctx.offer=s:pending(ctx.actor)
    local request=copy(ctx.offer)
    if request then
        refs.request(ctx,request,describe,copy)
        if ctx.surface.disclosure~="legal" then request.preview=false end
    end
    ctx.snapshot = {version=1,revision=revision,view=data,routes=options,blocked=blocked,request=request}
    return copy(ctx.snapshot)
end

-- The cache belongs to one actor and one advertised revision. Retain only
-- successful public projections, never speculative sessions or caller tables.
local function preview(ctx,m,candidate)
    if candidate.offered or candidate.preview==false then return nil,"preview unavailable" end
    for _,item in ipairs(ctx.previews) do
        if inputs.same(item.input,m) then return copy(item.output) end
    end
    local branch=ctx.session:fork()
    local ok,value,outcome=pcall(inputs.apply,ctx,branch,candidate)
    if not ok or value==nil then return nil,"unavailable" end
    local projection=ctx.preview
    local data=present(ctx,view(branch,ctx.actor,projection),projection,refs.frame(ctx.references,true))
    local result={version=1,revision=m.revision,view=data,outcome=outcome}
    if #ctx.previews==32 then table.remove(ctx.previews,1) end
    ctx.previews[#ctx.previews+1]={input=inputs.key(m),output=result}
    return copy(result)
end

local function dispatch(ctx,m)
    if type(m)~="table" or m.version~=1 then return nil,"unsupported version" end
    if m.kind=="view" then return discover(ctx) end
    if m.kind~="submit" and m.kind~="preview" and m.kind~="choices" then return nil,"unsupported request" end
    local invalid=inputs.invalid(m)
    if invalid then return nil,invalid end
    if m.kind=="submit" then
        if type(m.id)~="string" or m.id=="" then return nil,"missing receipt id" end
        local prior = ctx.receipts[m.id]
        if prior then
            if inputs.same(prior.input,m) then return copy(prior.output) end
            return nil,"conflicting retry"
        end
    end
    if not ctx.snapshot or m.revision~=ctx.session:revision() or m.revision~=ctx.snapshot.revision then
        return nil,"stale view"
    end
    if m.kind=="choices" then return expand(ctx,m) end
    if (m.route~=nil)==(m.answer~=nil) then return nil,"choose one input" end
    local candidate=inputs.resolve(ctx,m)
    if not candidate then return nil,"unavailable" end
    if m.kind=="preview" then return preview(ctx,m,candidate) end
    local ok,value,outcome=pcall(inputs.apply,ctx,ctx.session,candidate)
    if not ok or value==nil then return nil,"unavailable" end
    local output = {version=1, revision=ctx.session:revision(), id=m.id,outcome=outcome}
    ctx.receipts[m.id] = {input=inputs.key(m),output=output}
    return copy(output)
end

return function(session, actor, surface)
    assert(surface.disclosure==nil or surface.disclosure=="legal" or surface.disclosure=="offered",
        "unknown route disclosure policy")
    local ctx = {session=session,actor=actor,surface=surface,receipts={},references=refs.new(surface.public)}
    ctx.fields=refs.projection(session,surface.fields or {})
    ctx.preview=refs.projection(session,surface.preview or {})
    return function(message) return dispatch(ctx,message) end
end
