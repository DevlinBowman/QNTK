-- Describe selected fact fields and the formal arguments that carry them
-- into later stages. A description never grants direct access to history.
local signature=require("lua.inputs").signature
local a=require("lua.author")
local Context={}
local stages={capture=true,admission=true,resolution=true}

local function field(name,kind,spec,used)
    assert(type(spec)=="table","expected field description for "..name)
    for key,value in pairs(spec) do
        assert(key=="concept" or key=="role" or key=="admission" or key=="resolution",
            "unknown evidence property "..key)
        assert(type(value)=="string" and value:match("^[%w_.]+$"),"invalid evidence "..key)
    end
    assert(not spec.concept or kind=="ref","expected reference field "..name)
    local bindings={capture=name}
    for stage,names in pairs(used) do
        local formal=spec[stage]
        if formal then
            assert(not names[formal],"duplicate "..stage.." argument "..formal)
            names[formal]=true
            bindings[stage]=formal
        end
    end
    return {name=name,type=kind,role=spec.role,concept=spec.concept,bindings=bindings}
end

function Context.declare(fact,fields)
    assert(fact.kind=="fact" and not fact.context,"expected an unannotated fact")
    local out,seen={},{}
    local used={admission={},resolution={}}
    for name,kind in signature(fact.params) do
        if fields[name] then
            out[#out+1]=field(name,kind,fields[name],used)
            seen[name]=true
        end
    end
    for name in pairs(fields) do assert(seen[name],"unknown occurrence field "..fact.name.."."..name) end
    assert(#out>0,"expected public occurrence fields")
    local copy={}
    for k,v in pairs(fact) do copy[k]=v end
    copy.context=out
    return copy
end

local function describe(fact,concepts)
    local fields={}
    for i,value in ipairs(fact.context) do
        local bindings={}
        for stage,key in pairs(value.bindings) do bindings[stage]=key end
        local concept=value.concept
        fields[i]={name=value.name,type=value.type,role=value.role,bindings=bindings,
            concept=concept and concepts[concept] and concept or nil}
    end
    return {kind="fact",category="occurrence",name=fact.name,fields=fields}
end

function Context.describe(book,rows)
    local concepts={}
    for _,def in ipairs(book.definitions) do
        if def.exported and def.category=="concept" then concepts[def.name]=true end
    end
    for _,def in ipairs(book.definitions) do
        if def.kind=="fact" and def.context then rows[#rows+1]=describe(def,concepts) end
    end
end

local function compatible(value,input,role)
    if value.type~=input.type or (role and value.role~=role) then return false end
    for _,concept in ipairs(input.concepts or {}) do
        if value.concept~=concept then return false end
    end
    return true
end

-- Only a unique, in-scope field may supply an implicit argument. The
-- enclosing rulebook is still responsible for admitting the generated call.
function Context.bind(event,stage,input,role)
    if not stages[stage] then return nil,"unknown evidence stage "..tostring(stage) end
    if not event then return nil,"no published occurrence in scope" end
    local choices,formal={},nil
    for _,value in ipairs(event.fields) do
        if value.bindings[stage] and compatible(value,input,role) then
            formal=value.bindings[stage]
            choices[#choices+1]=event.name.."."..value.name
        end
    end
    if #choices==0 then
        return nil,("no %s evidence from %s at %s"):format(role or input.type,event.name,stage)
    end
    if #choices>1 then return nil,"ambiguous evidence at "..stage.." — "..table.concat(choices,", ") end
    return a.arg(formal),choices[1].." at "..stage
end
return Context
