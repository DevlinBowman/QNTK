-- Give expansion authors named calls drawn only from a trusted rulebook's exported signatures.
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local arguments=require("lua.authoring.arguments")
local C={}

local function call(def)
    local name,invoke=def.name,D.invoker(def)
    local names,known=D.parameters(def.params),{}
    for _,key in ipairs(names) do known[key]=true end
    return function(inputs)
        if inputs==nil then inputs={} end
        assert(type(inputs)=="table",name.." expects named inputs")
        local values={}
        for key in pairs(inputs) do
            assert(known[key],name.." has no parameter "..tostring(key))
        end
        for i,key in ipairs(names) do
            assert(inputs[key]~=nil,name.." requires "..key)
            values[i]=inputs[key]
        end
        return invoke(unpack(values))
    end
end

-- Inspection detaches signatures. Calls retain the installed declaration.
local function published(book,visit)
    for _,def in ipairs(sequence(book.definitions,"definitions")) do
        if def.exported and not def.measurement then
            local row={kind=def.kind,name=def.name,params=def.params or "",result=def.result or "void"}
            visit(row,def.declaration)
        end
    end
end

function C.describe(book,options)
    local public={}
    published(book,function(row) public[#public+1]=row end)
    if options and options.semantics then
        require("lua.standard.authoring.vocabulary.requirements").describe(book,public)
    end
    if options and options.occurrences then
        require("lua.standard.authoring.vocabulary.fact_context").describe(book,public)
        require("lua.standard.consequences").describe(book,public)
    end
    table.sort(public,function(x,y) return x.name<y.name end)
    return public
end

function C.interface(book)
    local api={}
    published(book,function(row,owner)
        row.declaration=owner
        api[row.name]=arguments.call(row.name,call(row))
    end)
    return api
end

C.inputMapper=require("lua.standard.authoring.vocabulary.input_mapper")

function C.measure(call,event,subject)
    return require("lua.standard.outcomes.authoring.expressions").measure(call,event,subject)
end

function C.occurrence(event,position)
    return require("lua.standard.outcomes.authoring.expressions").occurrence(event,position)
end

function C.capture(key,call)
    return require("lua.standard.outcomes.authoring.expressions").capture(key,call)
end

-- Preserve nil for optional API lookups. If an expansion fails to build, include the names
-- it tried to look up without granting access to any private declarations.
local function expand(book,factory)
    local missing={}
    local api=setmetatable(C.interface(book),{__index=function(_,key)
        missing[#missing+1]=tostring(key)
    end})
    local ok,result=pcall(factory,api)
    if ok then return result end
    if #missing==0 then error(result,0) end
    local report=require("lua.authoring.diagnostic").authoring(result)
    report.unpublished=missing
    report.hint="Names absent from the public API include "..table.concat(missing,", ")..". Check C.describe(book)."
    error(report,0)
end

function C.install(book,abilities)
    if type(abilities)=="function" then abilities=expand(book,abilities) end
    local defs={}
    local lower=require("lua.standard.outcomes.compilation.compiler")(book,defs)
    if type(abilities)=="table" and abilities.kind then abilities={abilities} end
    for _,ability in ipairs(sequence(abilities,"Abilities")) do
        assert(ability.kind=="ability","expected an ability definition")
        -- Retain the symbolic owner for inspection. Expansion programs
        -- cannot confer export rights, routes or gameplay authority.
        local body=lower(ability.body)
        defs[#defs+1]={kind="ability",name=ability.name,params=ability.params,
            result=ability.result,body=body,declaration=ability.declaration}
    end
    return D.compose(book,{definitions=defs})
end

function C.check(library,book,abilities,onError,onWarning)
    return require("lua.strata").check(library,function()
        local base=book
        if type(book)=="function" then base=book() end
        return C.install(base,abilities)
    end,onError,onWarning)
end

return arguments.exports("C.",C)
