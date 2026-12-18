-- Derive uses from executable programs, including commands and rules
-- with no separately authored symbol. Never infer links from a name prefix.
local executable=require("lua.symbol.executable")
local a=require("lua.author")
local Symbol=require("lua.symbol")
local observation=require("lua.symbol.observation")
local generatedOwner=require("lua.symbol.program")
local obligations=require("lua.standard.symbols.obligations")
local verified=require("lua.standard.symbols.fields").verified
local applications=require("lua.standard.symbols.applications")

local function owner(graph,def)
    local id,kind,name=generatedOwner(def.phase and {kind="rule",name=def.name} or def)
    if not graph.programOwners[id] then
        local contract={params=def.params,returns=def.result,phase=def.phase,on=def.on}
        graph.programOwners[id]=graph.api.define(kind,name,contract)
    end
    return graph.programOwners[id]
end

-- Generated instructions can name a local application before the target
-- program exists. Resolve the explicit site against the final typed export.
local function generated(graph,source,use,target)
    assert(source and source.id==use.owner,"foreign generated use "..use.site)
    local node=graph.nodes[source.id]
    assert(node.applications and node.applications[use.site],"unknown application "..use.site)
    local path=use.site.."."..use.role
    for _,edge in ipairs(node.uses) do
        if edge.site==path and edge.id==target.id then return end
    end
    graph:use(source,path,target,{application=use.site,role=use.role})
end

local function index(graph,def,exports,programs,order,pending)
    local source=def.declaration
    if source then graph:declare(source) end
    local function record(op,value)
        if not graph.api.is(value) then return end
        if not source then
            source=owner(graph,def)
            graph:declare(source)
        end
        local seen=graph.indexed[source] or {}
        graph.indexed[source]=seen
        local key=op.."."..value.id
        if seen[key] then return end
        seen[key]=true
        graph:use(source,op,value)
    end
    if def.on then record(def.phase,observation.resolve(exports,def)) end
    local required
    local function inspect(token,compact)
        if pending and token.applicationFields then
            required=obligations.consume(pending,token,required,compact)
        elseif token.sourceUse or (token.undertaking and token.applicationSite) then
            assert(verified(token),"unverified application link in "..def.name)
        end
        if compact then return end
        local target=Symbol.target(exports,token)
        local use=token.sourceUse
        if use and use.index then applications.verify(graph,source,token) end
        if use and use.site and graph.api.is(target) then
            generated(graph,source,use,target)
        elseif target~=source then record(token.op,target) end
        if token.constant then record("constant."..token.property,token.constant) end
        local replacement=Symbol.replacement(token,exports)
        if replacement then record(token.op..".replacement",replacement)
        else record(token.op,token.member) end
    end
    if programs then
        local alternate=executable.record(programs,def,inspect,order)
        if alternate and required then obligations.finish(required,"compact "..def.name) end
    else a.visit(def.body or {},inspect) end
    if source and def.name and not def.phase then
        graph.operations[def.name]={id=source.id}
    end
end

local M={}
function M.index(graph,symbol,body)
    index(graph,{declaration=symbol,body=body})
end

function M.programs(graph,book)
    local exports=Symbol.programs(book.definitions)
    local programs=executable.new(book.routes)
    local pending=obligations.pending(graph)
    for _,def in ipairs(book.definitions) do index(graph,def,exports,programs,nil,pending) end
    for i,rule in ipairs(book.rules or {}) do index(graph,rule,exports,programs,i,pending) end
    obligations.finish(pending.missing,"book")
    return programs
end

return M
