-- Resolve named proposals once for probes, play and viewer expansion. Defer
-- only a completely absent group, never discard a later supplied input.
local sequence=require("lua.sequence")
local Discovery=require("lua.standard.targets.discovery")
local unpackValues=table.unpack or rawget(_G,"unpack")
local T={}

local function pack(session,actor,record,base,bindings)
    if bindings then
        for key in pairs(bindings) do
            if not record.inputNames[key] then return nil,{name=key,reason="unknown input"} end
        end
    end
    local args={unpackValues(sequence(base,"base arguments"))}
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

local function proposals(session,actor,inputs)
    if require("lua.symbol").is(inputs,"Action") then
        inputs=require("lua.standard.targets.domain").inputs(inputs,session,actor)
    end
    local record={inputs=sequence(inputs,"proposal inputs"),inputNames={}}
    for _,input in ipairs(record.inputs) do
        assert(type(input.name)=="string" and input.name~="","expected an input name")
        assert(not record.inputNames[input.name],"duplicate input "..input.name)
        assert((input.query~=nil)~=(input.values~=nil),"supply a query or values")
        record.inputNames[input.name]=true
    end
    return record
end

function T.choices(session,actor,record,base,bindings)
    if require("lua.symbol").is(record,"Action") then
        assert(not base or not next(base),"finite domains supply all arguments")
        record=proposals(session,actor,record)
        base={}
    end
    local args,input=pack(session,actor,record,base,bindings)
    if not args or not input then return nil,{} end
    return input.name,Discovery.options(session,actor,input,args)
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
    local function resolve(bindings,data)
        local route,args,input=T.request(session,actor,record,base,bindings)
        local candidate={command=(route or record.route)..".play",label=spec.label,
            args=args,data=data,references=spec.references}
        if route then candidate.probe={query=route..".allowed",args=args} end
        if input and route then candidate.direct=true end
        return candidate,input,args
    end
    local function detail(input,id)
        local data=describe(spec,input,id)
        data.input=input.name
        if input.payment then data.payment=true end
        return data
    end
    return Discovery.walk(session,actor,resolve,detail,spec.data)
end

-- Complete proposals have no deferred declaration. The viewer probes the
-- full command, including guards evaluated after its effects.
function T.discover(session,actor,inputs,offer)
    local record=proposals(session,actor,inputs)
    local function resolve(bindings)
        local args,input=pack(session,actor,record,{},bindings)
        assert(args,input and input.reason)
        if input then return nil,input,args end
        local proposal=assert(offer(bindings,args),"expected a complete proposal")
        return proposal
    end
    return Discovery.walk(session,actor,resolve)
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
