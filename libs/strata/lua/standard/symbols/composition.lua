-- Expand an ordered use under its Strata application. Each stage reports
-- against that same use, even if a parent assembles the final instructions.
local Symbols = require("lua.standard.symbols")
local source = require("lua.symbol.application")
local diagnostic = require("lua.authoring.diagnostic")
local transaction = require("lua.standard.symbols.transaction")
local contract = require("lua.standard.authoring.contract")
local sequence = require("lua.sequence")

local function bind(scope,site,role,use,context)
    local values = {}
    for key in pairs(use.definition.literals) do values[key] = use[key] end
    local register = scope:application(site,use.definition,{role=role,values=values})
    register(site,role)
    return scope:arguments(site,context)
end

local function single(...)
    assert(select("#",...)<=1,"return multiple contributions in one result table")
    local result = ...
    assert(result~=nil,"missing result")
    return result
end

local function produce(fn,...)
    assert(fn,"missing builder")
    return single(fn(...))
end

-- The proposed use is all we have until registration succeeds. Afterwards
-- every stage uses the application Strata registered on the owner's scope.
local function validated(tool,scope,site,role,item)
    local definition = type(item)=="table" and item.definition
    local proposed = source.describe(scope.owner.id,{
        site=site,role=role,definition=Symbols.is(definition) and definition.id or tool.symbol.id,
    })
    return diagnostic.run("validate",proposed,tool.check,item,scope.owner.name.."."..site)
end

return function(builders,verified)
    local function expand(scope,site,use,context,derive,assemble)
        local app = source.at(scope.node,site)
        local builder = builders[use.definition]
        if not builder then diagnostic.reject("build",app,"missing implementation for "..use.definition.id) end
        local part = diagnostic.run("build",app,produce,builder.build,use,context,derive)
        diagnostic.run("build",app,contract.outputs,builder.contract,part)
        if assemble then
            part = scope:outputs(site,part)
            part = diagnostic.run("assemble",app,produce,assemble,part,use,derive)
        end
        diagnostic.run("verify",app,verified,use)
        return part
    end

    local function ordered(scope,tool,role,items,context,assemble)
        local parts = {}
        for i,item in ipairs(items) do
            local site = tool:site(role,i)
            local use = validated(tool,scope,site,role,item)
            local derive = bind(scope,site,role,use,context)
            local part = expand(scope,site,use,context,derive,assemble)
            parts[i] = scope:lower(part,site)
        end
        return parts
    end

    return function(tool,owner,role,context,scope,assemble)
        assert(assemble==nil or type(assemble)=="function","expected an application builder")
        local items = sequence(owner[role],role)
        scope = scope or Symbols.catalog():scope(owner)
        assert(scope.owner==owner,"expected a scope for "..owner.name)
        return transaction.run(scope,ordered,tool,role,items,context,assemble)
    end
end
