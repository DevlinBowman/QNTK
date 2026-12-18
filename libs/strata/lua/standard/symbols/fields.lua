-- Preserve the inputs and executable outputs of a checked application.
-- The expansion owns their instruction evidence until publication.
local S=require("lua.symbol")
local applications=require("lua.standard.symbols.applications")
local expansions=require("lua.standard.symbols.expansions")
local authored,original=expansions("declaration instruction",nil,true)
-- Checked outputs retain their entire instruction. A directly linked call
-- may still have its operands composed before the program is published.
local function evidence(token)
    if token.applicationFields or token.undertaking then return token end
    return {op=token.op,name=token.name,sourceUse=token.sourceUse}
end
local linked,verified=expansions("linked declaration instruction",evidence,true)
local arguments=require("lua.authoring.arguments")
local diagnostic=require("lua.authoring.diagnostic")
local source=require("lua.symbol.application")
local M={}

local function attach(expression,owner,index)
    if expression.applicationFields then
        assert(original(expression),"unverified declaration input")
    end
    local result={}
    for key,value in pairs(expression) do result[key]=value end
    local sources=S.snapshot(expression.applicationFields or {})
    sources[#sources+1]={owner=owner,index=index}
    result.applicationFields=sources
    return authored(result)
end

M.capture=require("lua.standard.symbols.contributions")(attach)

-- Use declaration edges before lowering adds any executable calls. Equal
-- handles in different list positions must retain separate obligations.
local function references(scope,site)
    local fields={}
    local prefix=site.."."
    for index,edge in ipairs(scope.node.uses) do
        if edge.site:sub(1,#prefix)==prefix and not edge.details then
            local key=edge.site:sub(#prefix+1)
            if key~="definition" then
                fields[#fields+1]={index=index,key=key,path=scope.owner.id.."."..edge.site}
            end
        end
    end
    return fields
end

local function derive(scope,field,build,context)
    local edge=scope.node.uses[field.index]
    local declaration=scope.graph.ids[edge.id]
    local expression
    if build==nil then
        assert(declaration.build,field.path.." requires an instruction builder")
        expression=declaration:build(context)
    else
        expression=build(declaration)
    end
    assert(type(expression)=="table" and expression.op,field.path.." expected a Strata instruction")
    return attach(expression,scope.owner,field.index)
end

function M.arguments(scope,site,context)
    local binding=applications.binding(scope.graph,scope.owner,site)
    assert(binding and binding.application==site,"expected a bound application")
    assert(not binding.fields,"already bound inputs at "..site)
    binding.fields=references(scope,site)
    local app=scope.node.applications[site]
    local function resolve(key,build)
        if app.values[key]~=nil and build==nil then
            return applications.argument(scope.graph.ids[app.definition],key)
        end
        for _,field in ipairs(binding.fields) do
            if not field.output and field.key==key then return derive(scope,field,build,context) end
        end
        error("unknown declaration input "..tostring(key),0)
    end
    local function from(key,build)
        local ok,value=pcall(resolve,key,build)
        if not ok then diagnostic.reject("derive",source.at(scope.node,site),value,tostring(key)) end
        return value
    end
    return arguments.call(site.." input",from)
end

-- Only instructions retained by the enclosing assembler reach this point.
function M.lower(scope,site,source,token)
    local binding=applications.binding(scope.graph,scope.owner,site)
    -- A primitive has no callable target. Keep only its setup reference
    -- to the same application, never a synthetic call or a field read.
    if binding and not token.sourceUse then
        token.applicationSite={owner=scope.owner.id,site=binding.application}
    end
    if binding and binding.fields then binding.executable=true end
    if source.op=="application_value" and source.applicationFields then
        token.applicationFields=S.snapshot(source.applicationFields)
    end
    if token.applicationFields then
        assert(original(source),"unverified declaration input at "..site)
    end
    for _,ref in ipairs(token.applicationFields or {}) do
        local match
        for _,field in ipairs(binding and binding.fields or {}) do
            if field.index==ref.index and ref.owner==scope.owner then match=field break end
        end
        assert(match,"foreign declaration input at "..scope.owner.id.."."..site)
        match.linked=true
    end
    if source.op=="application_value" and binding and binding.fields then
        local refs=token.applicationFields or {}
        refs[#refs+1]={owner=scope.owner,index=token.applicationInput}
        token.applicationFields=refs
    end
    if token.applicationFields or token.sourceUse then linked(token) end
end

-- Generated receipts acquire the same instruction proof as scoped calls.
function M.generated(token,app,role)
    if token.undertaking then
        token.applicationSite={owner=app.owner.id,site=app.site}
    else
        token.sourceUse={owner=app.owner.id,site=app.site,role=role}
    end
    return linked(token)
end

function M.check(scope,site)
    local binding=applications.binding(scope.graph,scope.owner,site)
    if not (binding and binding.fields) then return end
    local app=scope.node.applications[binding.application]
    for _,field in ipairs(binding.fields) do
        if not field.linked then
            local why=field.output and "discarded executable output" or "unconsumed declaration input"
            diagnostic.reject(field.output and "assemble" or "lower",source.at(scope.node,app.site),why,field.key)
        end
    end
    if binding.executable then
        local missing
        for key,value in pairs(app.values) do
            local scalar=type(value)=="number" or type(value)=="boolean"
            if scalar and not (app.reads and app.reads[key]) and (not missing or key<missing) then
                missing=key
            end
        end
        if missing then
            diagnostic.reject("lower",source.at(scope.node,app.site),"unconsumed application argument",missing)
        end
    end
end

M.verified=verified
return M
