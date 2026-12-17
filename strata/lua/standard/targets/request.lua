-- Resolve named proposals once for probes, play and viewer expansion. Defer
-- only a completely absent group, never discard a later supplied input.
local sequence=require("lua.sequence")
local T={}

local function pack(session,actor,record,base,bindings)
    if bindings then
        for key in pairs(bindings) do
            if not record.inputNames[key] then return nil,{name=key,reason="unknown input"} end
        end
    end
    local args={unpack(sequence(base,"base arguments"))}
    for i,input in ipairs(record.inputs) do
        local value=bindings and bindings[input.name]
        if input.kind=="optional_ref" and value~=nil and (type(value)~="number" or value<=0) then
            return nil,{name=input.name,reason="invalid input"}
        end
        if value==nil and input.waived and session:query(actor,input.waived,args)==1 then
            assert(input.kind=="optional_ref","waived selection needs an optional binding")
            value=0
        end
        if value==nil then return args,input,i end
        args[#args+1]=value
    end
    return args
end

function T.request(session,actor,record,base,bindings)
    local args,input,index=pack(session,actor,record,base,bindings)
    if not args then return nil,nil,input end
    if not input then return record.route,args end
    if not record.direct or index~=record.fixed+1 then return nil,args,input end
    for i=index+1,#record.inputs do
        if bindings and bindings[record.inputs[i].name]~=nil then return nil,args,input end
    end
    return record.route..".declare",args,input
end

function T.choices(session,actor,record,base,bindings)
    local args,input=pack(session,actor,record,base,bindings)
    if not args or not input then return nil,{} end
    return input.name,session:query_items(actor,input.query,args)
end

function T.project(session,actor,record,base,proposals)
    local batch={}
    for i,bindings in ipairs(sequence(proposals,"target proposals")) do
        local args,missing=pack(session,actor,record,base,bindings)
        assert(not missing,"projection requires complete proposals")
        batch[i]={query=record.route..".allowed",args=args}
    end
    return session:probe(actor,batch)
end

local function refusal(input)
    return {ok=false,status=input.reason and "blocked" or "incomplete",reason=input.reason,parameter=input.name}
end

function T.check(session,actor,record,base,bindings)
    local route,args,input=T.request(session,actor,record,base,bindings)
    if not route then return refusal(input) end
    return session:probe(actor,{{query=route..".allowed",args=args}})[1]
end

function T.submit(session,actor,record,base,bindings)
    local route,args,input=T.request(session,actor,record,base,bindings)
    if not route then return nil,input.reason or "missing "..input.name,refusal(input) end
    return session:submit(actor,route..".play",args)
end

-- A host chooses which actions are public. Re-read their current proposals
-- per view and let the endpoint substitute opaque identities for every choice.
function T.offers(session,actor,actions,present)
    local rows={}
    for _,action in ipairs(sequence(actions,"public actions")) do
        assert(require("lua.symbol").is(action,"Action"),"expected a declared action")
        local row=session:record("Targets",action.id)
        assert(session:defines(action),"uninstalled action "..action.id)
        rows[#rows+1]={action=action,row=row}
    end
    return function(data)
        local out={}
        for _,entry in ipairs(rows) do
            local display=present and present(entry.action,data) or {}
            local offer=T.candidate(session,actor,entry.row,{},{
                label=display.label or entry.action.name,data=display.data or {},describe=display.describe,
                references={"value",{key="occurrence",kind="work"}},
            })
            if offer then out[#out+1]=offer end
        end
        return out
    end
end

local function describe(spec,input,id)
    if spec.describe then return spec.describe(input,id) end
    if input.kind=="event" then return {occurrence=id} end
    return {value=id}
end

function T.candidate(session,actor,record,base,spec)
    local function node(bindings,data)
        local route,args,input=T.request(session,actor,record,base,bindings)
        local candidate={command=(route or record.route)..".play",label=spec.label,
            args=args,data=data,references=spec.references}
        if route then candidate.probe={query=route..".allowed",args=args} end
        if not input then return candidate end
        if route then candidate.direct=true end
        local items=session:query_items(actor,input.query,args)
        if #items==0 then return nil end
        candidate.expand=function()
            local out={}
            for _,id in ipairs(items) do
                local nextInputs={}
                for k,v in pairs(bindings) do nextInputs[k]=v end
                nextInputs[input.name]=id
                local detail=describe(spec,input,id)
                detail.input=input.name
                if input.payment then detail.payment=true end
                local child=node(nextInputs,detail)
                if child then out[#out+1]=child end
            end
            return out
        end
        return candidate
    end
    return node({},spec.data)
end

function T.inspect(session,schema,work,describe)
    local rows={}
    if schema.targets then
        for i,id in ipairs(session:items(work.args[schema.targets])) do
            rows[i]=describe(id,schema.labels and schema.labels[i])
        end
    end
    for _,slot in ipairs(schema.occurrences or {}) do
        local item={input=slot.name,occurrence=work.args[slot.slot]}
        if item.occurrence~=0 then table.insert(rows,math.min(slot.index,#rows+1),item) end
    end
    return rows
end

return T
