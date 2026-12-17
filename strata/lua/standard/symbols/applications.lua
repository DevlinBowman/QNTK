-- Give each use of a definition its own identity inside the declaring scope.
-- Expansion assigns the resulting fields to that use before ordinary linking.
local M={}

local literals=require("lua.symbol.literals")
local S=require("lua.symbol")
local a=require("lua.author")

-- The caller names a slot on the shared definition. The enclosing use
-- supplies its value when the output path is known.
function M.argument(definition,key)
    assert(S.is(definition),"expected a declared definition")
    local kind=(definition.literals or {})[key]
    assert(kind=="integer" or kind=="boolean",definition.id.." expected scalar argument "..tostring(key))
    return {op="application_value",definition=definition,name=key}
end

local function own(bindings,site,role,path)
    assert(type(path)=="string" and path~="","expected an expansion path")
    assert(type(role)=="string" and role~="","expected an application role")
    assert(not bindings[path],"conflicting applications at "..path)
    bindings[path]={application=site,role=role}
end

function M.apply(scope,site,definition,spec)
    local graph,node=scope.graph,scope.node
    assert(graph.api.is(definition),"expected a declared definition")
    assert(type(site)=="string" and site~="","expected an application site")
    spec=spec or {}
    local apps=node.applications or {}
    assert(not apps[site],"duplicate application "..site)
    assert(spec.parent==nil or apps[spec.parent],"unknown parent application "..tostring(spec.parent))
    local role=spec.role or "part"
    assert(type(role)=="string" and role~="","expected an application role")
    local instance={site=site,definition=definition.id,parent=spec.parent,role=role,
        values=literals(definition.id,definition,spec.values or {})}
    graph:use(scope.owner,site,definition,{application=site,role="definition"})
    -- Inspection holds the expression's operation. Keep the actual expression
    -- in this scope only until the binder lowers its reads.
    for key,value in pairs(instance.values) do
        if type(value)=="table" then
            scope.expressions=scope.expressions or {}
            scope.expressions[site]=scope.expressions[site] or {}
            scope.expressions[site][key]=S.snapshot(spec.values[key])
        end
    end
    apps[site],node.applications=instance,apps
    graph.expansions=graph.expansions or {}
    local bindings=graph.expansions[scope.owner] or {}
    graph.expansions[scope.owner]=bindings
    local function bind(path,member) own(bindings,site,member,path) end
    return require("lua.authoring.arguments").call(site,bind)
end

-- The nearest explicitly owned output supplies the context for its nested
-- calls. Preserve existing selector, payment and other use-specific details.
function M.binding(graph,owner,path)
    local bindings=graph.expansions and graph.expansions[owner]
    if not bindings then return end
    while path do
        if bindings[path] then return bindings[path] end
        path=path:match("^(.*)%.[^.]+$")
    end
end

function M.details(graph,owner,path,details)
    if details and details.application then return details end
    local match=M.binding(graph,owner,path)
    if not match then return details end
    local result={}
    for key,value in pairs(details or {}) do result[key]=value end
    result.application,result.role=match.application,match.role
    return result
end

function M.read(scope,token,path,visiting)
    local graph=scope.graph
    local use=M.details(graph,scope.owner,path)
    local app=use and scope.node.applications[use.application]
    assert(app and graph.ids[app.definition]==token.definition,"unbound application argument at "..path)
    local key=token.name
    local value=app.values[key]
    assert(value~=nil,"missing application argument at "..path)
    if type(value)=="table" then
        local expression=scope.expressions[app.site][key]
        assert(expression.op~="application_value","recursive application argument at "..path)
        value=graph:lower(scope.owner,expression,path,scope,visiting)
    else
        value=a.lower({value})[1]
    end
    value.applicationInput=path
    app.reads=app.reads or {}
    local reads=app.reads[key] or {}
    reads[#reads+1]=path
    app.reads[key]=reads
    return value
end

-- A mapper may wrap a base input with a live adjustment. Follow the
-- original operand through the wrapper, never a coincidentally equal value.
local function consumes(input,path,expected)
    if input==nil then return false end
    local found=false
    a.visit({input},function(token)
        if token.applicationInput~=path then return end
        if type(expected)=="table" then
            found=token.op==expected.expression
        else
            local scalar=a.lower({expected})[1]
            found=token.op==scalar.op and token.value==scalar.value
        end
    end)
    return found
end

function M.verify(graph,owner,call)
    local use=call.sourceUse
    local node=owner and graph.nodes[owner.id]
    local edge=node and node.uses[use.index]
    local site=edge and edge.details and edge.details.application
    local app=site and node.applications[site]
    if not app or not app.reads then return end
    local prefix=edge.site:gsub("%.name$","")..".inputs."
    for key,paths in pairs(app.reads) do
        for _,path in ipairs(paths) do
            if path:sub(1,#prefix)==prefix then
                local slot=tonumber(path:sub(#prefix+1):match("^%d+"))
                assert(call.inputs and consumes(call.inputs[slot],path,app.values[key]),
                    "changed application argument "..owner.id.."."..site.."."..key.." at "..path)
            end
        end
    end
end

return M
