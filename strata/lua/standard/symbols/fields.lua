-- Bind a named contract reference to the instruction it produces. The
-- existing expansion owns this setup evidence until the book is sealed.
local S=require("lua.symbol")
local applications=require("lua.standard.symbols.applications")
local expansions=require("lua.standard.symbols.expansions")
local authored,original=expansions("declaration instruction",nil,true)
local linked,verified=expansions("linked declaration instruction",nil,true)
local arguments=require("lua.authoring.arguments")
local M={}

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
    local result={}
    for key,value in pairs(expression) do result[key]=value end
    local sources=S.snapshot(expression.applicationFields or {})
    sources[#sources+1]={owner=scope.owner,index=field.index}
    result.applicationFields=sources
    return authored(result)
end

function M.arguments(scope,site,context)
    local binding=applications.binding(scope.graph,scope.owner,site)
    assert(binding and binding.application==site,"expected a bound application")
    assert(not binding.fields,"already bound inputs at "..site)
    binding.fields=references(scope,site)
    scope.checkedInputs=true
    local app=scope.node.applications[site]
    local function from(key,build)
        if app.values[key]~=nil and build==nil then
            return applications.argument(scope.graph.ids[app.definition],key)
        end
        for _,field in ipairs(binding.fields) do
            if field.key==key then return derive(scope,field,build,context) end
        end
        error(scope.owner.id.."."..site.." unknown declaration input "..tostring(key),2)
    end
    return arguments.call(site.." input",from)
end

-- Only instructions retained by the enclosing assembler reach this point.
function M.lower(scope,site,source,token)
    local binding=applications.binding(scope.graph,scope.owner,site)
    if binding and binding.fields then
        binding.executable=true
        if source.op=="application_value" then
            token.applicationFields={{owner=scope.owner,index=token.applicationInput}}
            linked(token)
            return
        end
    end
    if not token.applicationFields then return end
    assert(original(source),"unverified declaration input at "..site)
    for _,ref in ipairs(token.applicationFields) do
        local match
        for _,field in ipairs(binding and binding.fields or {}) do
            if field.index==ref.index and ref.owner==scope.owner then match=field break end
        end
        assert(match,"foreign declaration input at "..scope.owner.id.."."..site)
        match.linked=true
    end
    linked(token)
end

function M.check(scope,site)
    local binding=applications.binding(scope.graph,scope.owner,site)
    if not (binding and binding.fields) then return end
    for _,field in ipairs(binding.fields) do
        assert(field.linked,"unconsumed declaration input "..field.path)
    end
    if binding.executable then
        local app=scope.node.applications[binding.application]
        for key,value in pairs(app.values) do
            if type(value)=="number" or type(value)=="boolean" then
                assert(app.reads and app.reads[key],
                    "unconsumed application argument "..scope.owner.id.."."..app.site.."."..key)
            end
        end
    end
end

-- Scalar read paths already come from the application binder. Multiple
-- operands may use one slot, including through an adjustment.
local function operands(pending,wanted,owner,app)
    for key,reads in pairs(app.reads or {}) do
        local field={path=owner.id.."."..app.site.."."..key}
        for _,path in ipairs(reads) do wanted[path]=field end
        pending.missing[field]=true
    end
end

-- A builder may return several parts. Only installed instructions count.
-- Rebuild this check per publication, including after a catalog transform.
function M.pending(graph)
    local pending={missing={}}
    for owner,bindings in pairs(graph.expansions or {}) do
        local wanted={}
        for _,binding in pairs(bindings) do
            if binding.executable then
                operands(pending,wanted,owner,graph.nodes[owner.id].applications[binding.application])
            end
            for _,field in ipairs(binding.fields or {}) do
                wanted[field.index]=field
                pending.missing[field]=true
            end
        end
        if next(wanted) then pending[owner]=wanted end
    end
    return pending
end

-- The compact body must retain the same field uses as its full program.
-- Reusing an unrelated program's instruction cannot satisfy this check.
function M.consume(pending,token,required,compact)
    assert(verified(token),"unverified declaration instruction")
    required=required or {}
    for _,ref in ipairs(token.applicationFields) do
        local wanted=pending[ref.owner]
        local field=wanted and wanted[ref.index]
        assert(field,"foreign declaration input on "..ref.owner.id)
        if compact then
            assert(required[field]~=nil,"unexpected compact use of "..field.path)
            required[field]=false
        else
            pending.missing[field]=nil
            required[field]=true
        end
    end
    return required
end

function M.finish(required,label)
    local first
    for field,missing in pairs(required) do
        if missing and (not first or field.path<first) then first=field.path end
    end
    if first then error("missing executable use of "..first.." in "..label,0) end
end

return M
