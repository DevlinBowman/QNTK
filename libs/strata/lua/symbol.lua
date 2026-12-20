-- Give authored definitions nominal identity. Only setup sees these handles.
-- The public catalog and compiled programs retain ordinary names and typed records.
local S={}
local text=require("lua.native_text")
local arguments=require("lua.authoring.arguments")
local declarations=setmetatable({},{__mode="k"})
-- A normalized expansion may be nested in a nominal declaration. Its
-- detached copies must verify against the same original producer output.
local proofs
function S.snapshotRecords()
    proofs=proofs or setmetatable({},{__mode="k"})
    return setmetatable({},{
        __index=function(owner,value)
            local proof=proofs[value]
            if proof and proof.owner==owner then return proof.entry end
        end,
        __newindex=function(owner,value,entry)
            assert(not proofs[value],"already recorded expansion")
            proofs[value]={owner=owner,entry=entry}
        end,
    })
end
-- Detach structured data without duplicating nominal references. Preserve
-- aliases and cycles so the linker can report a cycle at its actual use.
local function snapshot(value,seen)
    if type(value)~="table" or declarations[value] then return value end
    seen=seen or {}
    if seen[value] then return seen[value] end
    local copy={}
    seen[value]=copy
    if proofs and proofs[value] then proofs[copy]=proofs[value] end
    for key,item in pairs(value) do copy[key]=snapshot(item,seen) end
    return copy
end
S.snapshot=snapshot

local function handle(info,behavior)
    info=snapshot(info)
    local key=setmetatable({},{
        __index=function(_,key)
            if behavior and behavior.methods and behavior.methods[key] then return behavior.methods[key] end
            if behavior and key=="build" then return behavior.build end
            if behavior and key=="classification" and behavior.classification then
                return behavior.classification
            end
            return snapshot(info[key])
        end,
        __call=behavior and behavior.call,
        __metatable=false,
        __newindex=function() error("immutable declaration",2) end,
        __tostring=function() return info.id or info.name end,
    })
    declarations[key]=info
    return key
end

local function declare(kind,name,contract,behavior)
    assert(type(kind)=="string" and kind:match("^[%a_][%w_]*$"),"invalid symbol kind")
    assert(type(name)=="string" and text(name)~="","expected a stable symbol name")
    local info={kind=kind,name=name,id=kind.."."..name}
    for k,v in pairs(contract or {}) do
        assert(type(k)=="string" and info[k]==nil,"reserved symbol field "..tostring(k))
        info[k]=v
    end
    if kind=="Action" and info.public~=nil then
        assert(type(info.public)=="boolean","expected boolean public on "..info.id)
    end
    if info.extends then assert(S.is(info.extends,kind),"expected a parent of the same kind") end
    if info.inputs then
        for _,v in ipairs(require("lua.sequence")(info.inputs,"symbol inputs")) do
            assert(S.is(v),"expected a declared input type")
        end
    end
    return handle(info,behavior)
end

local function invoke(self,...)
    return require("lua.author").invoke(self,...)
end

-- Thing is an authoring classification of a Concept. It has the same
-- nominal identity and executable contract as other Concepts.
function S.thing(name, contract, methods)
    return declare("Concept", name, contract, {call = invoke, classification = "Thing", methods = methods})
end

function S.define(kind,name,contract)
    local callable=kind=="Query" or kind=="Concept" or kind=="Relation"
    return declare(kind,name,contract,callable and {call=invoke} or nil)
end

-- A declaration may build its program and adapt the author's arguments.
-- Only its data contract crosses the boundary into the compiled catalog.
function S.executable(kind,name,spec)
    assert(type(spec.build)=="function","missing definition body for "..name)
    assert(spec.call==nil or type(spec.call)=="function","invalid author call for "..name)
    local contract={}
    for key,value in pairs(spec) do
        if key~="build" and key~="call" then contract[key]=value end
    end
    local call=spec.call and arguments.method(name,spec.call)
    if not call and (kind=="Action" or kind=="Query" or kind=="Pattern") then call=invoke end
    return declare(kind,name,contract,{build=arguments.method(name..":build",spec.build),call=call})
end

function S.is(value,kind)
    local info=declarations[value]
    return info~=nil and info.id~=nil and (kind==nil or info.kind==kind)
end

-- Keep nominal handles in declarations. Resolve their keys only at a
-- boundary which consumes compiled names, including metadata inspection.
function S.name(value,kind)
    if type(value)=="string" then return value end
    assert(S.is(value,kind),"expected "..(kind or "symbol").." reference")
    return value.name
end

-- Generated helpers share their owner's identity for evidence. Only the
-- owner's own program can receive its call contract and publication policy.
function S.primary(definition,kind)
    local owner=definition.declaration
    if S.is(owner,kind) and definition.name==owner.name then return owner end
end

-- The decision shares admission with its operation. A check or another
-- helper may share the same declaration without representing either one.
function S.actionOf(definition)
    local owner=definition.declaration
    if not S.is(owner,"Action") then return end
    if definition.kind=="query" and definition.decisionFor==owner.name then return owner end
    if definition.kind=="procedure" then return S.primary(definition,"Action") end
end

-- Native instructions use names. Check typed references before discarding
-- identity, including books opened without building an inspection catalog.
function S.programs(definitions)
    local owners={}
    for _,def in ipairs(definitions) do
        -- nil means a fragment has not supplied the program yet.
        owners[def.name]=def.declaration or false
    end
    return owners
end

-- Keep the executable name distinct from its owner. A generated check
-- and its Action can share an owner without becoming interchangeable.
function S.programName(owners,reference)
    if type(reference)=="string" then return text(reference) end
    local name=S.name(reference)
    local owner=owners[name]
    -- Query contracts may describe plain programs. Typed actions and
    -- operations carry execution authority and must keep their owner.
    if owner or (owner==false and (S.is(reference,"Action") or S.is(reference,"Operation"))) then
        assert(owner==reference,"foreign declaration "..reference.id)
    end
    return name
end

function S.resolve(owners,reference)
    return owners[S.programName(owners,reference)] or reference
end

-- Only operations that address programs can link a bare name. A variable,
-- field or prompt with the same spelling has no such dependency.
local targets={
    call=true,attempt=true,permits=true,again=true,queue=true,enqueue=true,emit=true,publish=true,
    rewrite=true,rewrite_at=true,retarget=true,retarget_at=true,pending=true,pending_at=true,
    matching=true,matching_at=true,copy_resolved=true,copy_pending=true,copy_cancelled=true,
    history=true,history_through=true,history_by=true,count_by=true,event_count=true,
    events=true,events_by=true,results=true,outcomes=true,event_arg=true,event_result=true,
    is_event=true,ancestor=true,retract=true,seen=true,last=true,last_at=true,
}
function S.addressesProgram(token)
    return token.name~=nil and (targets[token.op] or S.is(token.name,"Action") or S.is(token.name,"Fact"))
end

-- The second operand of a rewrite is another executable. Other members
-- are fields, parameter names or locals even if their spellings coincide.
function S.replacement(token,owners)
    if token.op~="rewrite" and token.op~="rewrite_at" then return end
    if owners then return S.resolve(owners,token.member) end
    return token.member
end

function S.target(owners,token)
    local name=token.name
    local owner=token.programOwner
    if owner~=nil then
        if not S.is(owner) then error("invalid program owner for "..tostring(name),2) end
        -- An imported helper has its own name. A scoped primary call
        -- still follows exactly the same contract as a direct reference.
        if name~=owner.name then
            if owners and owners[name]~=nil and owners[name]~=owner then
                error("foreign declaration "..owner.id.." for "..tostring(name),2)
            end
            return owner
        end
        name=owner
    end
    if owners and (owner or S.addressesProgram(token)) then
        return S.resolve(owners,name)
    end
    return name
end

function S.binding(name,concept,fields)
    assert(S.is(concept),"expected a declared binding type")
    assert(type(name)=="string" and name:match("^[%a_][%w_]*$"),"invalid binding name")
    local info={name=name,result=concept}
    for k,v in pairs(fields or {}) do
        assert(k~="id" and info[k]==nil,"reserved binding field "..tostring(k))
        info[k]=v
    end
    return handle(info)
end

function S.bound(value)
    local info=declarations[value]
    return info~=nil and not info.id
end

function S.fields(symbol)
    local fields={}
    for key,value in pairs(assert(declarations[symbol],"expected a symbol")) do
        if key~="id" and key~="name" and key~="kind" then fields[key]=value end
    end
    return snapshot(fields)
end

return S
