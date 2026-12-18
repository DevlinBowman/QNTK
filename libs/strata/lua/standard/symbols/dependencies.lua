-- Close a book over its executable references before indexing it. Builders that
-- need match data can supply several related operations from a single fragment.
local a=require("lua.author")
local S=require("lua.symbol")
local D=require("lua.standard.definition")
local ownership=require("lua.standard.composition.ownership")
local M={}

-- A prerequisite can become a plain name when lowering an ability.
-- Keep its executable handle until the whole rulebook is available.
function M.link(graph,owner,site,symbol,scope,call)
    local name=graph:use(owner,site,symbol)
    if call and graph.nodes[owner.id].applications then
        local uses=graph.nodes[owner.id].uses
        local edge=uses[#uses]
        if edge.details and edge.details.application then
            call.sourceUse={owner=owner.id,index=#uses,argument=edge.site}
        end
    end
    if scope and symbol.build and S.is(symbol,"Query") then
        graph.queries[symbol.id]=symbol
    end
    return name
end

function M.provide(graph,primary,build,...)
    assert(type(build)=="function","expected a dependency builder")
    local provider={primary=primary,build=build}
    graph.providers=graph.providers or {}
    graph.supplies=graph.supplies or {}
    for _,symbol in ipairs(require("lua.authoring.arguments").pack("provided definitions",primary,...)) do
        graph:declare(symbol)
        assert(not graph.providers[symbol],"duplicate provider for "..symbol.id)
        graph.providers[symbol]=provider
        graph.supplies[#graph.supplies+1]=symbol
    end
end

-- A conditional declaration can be the only consumer of a query or
-- operation. Follow its expressions before the operation body is assembled.
local function expressions(def,request)
    if not S.is(def,"Rule") then return def.body or {} end
    request(def.on)
    local values={def.when}
    local fields=def.fields or {}
    for _,name in ipairs(require("lua.standard.symbols.order")(fields)) do
        values[#values+1]=fields[name]
    end
    return values
end

local function references(book,request)
    for _,group in ipairs({book.definitions or {},book.rules or {}}) do
        for _,def in ipairs(group) do
            if def.observes then request(def.observes) end
            a.visit(expressions(def,request),function(token)
                if S.addressesProgram(token) or token.programOwner then request(S.target(nil,token)) end
                if token.member then request(S.replacement(token)) end
            end)
        end
    end
end

local function materialize(provider)
    if S.is(provider) then return D.compose({},provider) end
    local piece=assert(provider.build(provider.primary),"empty provider for "..provider.primary.id)
    if piece.kind and piece.name then piece={definitions={piece}} end
    return D.compose({},piece)
end

-- Only program references and explicitly linked roots authorize a build.
-- Merely publishing a symbol for inspection never runs its builder.
function M.resolve(graph,book)
    local providers=graph.providers or {}
    local installed=S.programs(book.definitions or {})
    local needed,queued,queue={},{},{}
    local function request(symbol)
        if not S.is(symbol) then return end
        local provider=providers[symbol] or (symbol.build and symbol)
        if not provider then return end
        graph:declare(symbol)
        if installed[symbol.name]~=nil then
            S.programName(installed,symbol)
            return
        end
        needed[symbol]=true
        if not queued[provider] then
            queued[provider]=true
            queue[#queue+1]=provider
        end
    end
    local missing={}
    for id,query in pairs(graph.queries) do
        if installed[query.name]==nil then missing[#missing+1]=id end
    end
    table.sort(missing)
    for _,id in ipairs(missing) do request(graph.queries[id]) end
    for _,symbol in ipairs(graph.supplies or {}) do if graph:used(symbol) then request(symbol) end end
    references(book,request)
    local parts={}
    for _,provider in ipairs(queue) do
        local piece=materialize(provider)
        for _,def in ipairs(piece.definitions) do
            if not ownership.shared(def) then
                assert(installed[def.name]==nil,"duplicate dependency "..def.name)
                installed[def.name]=def.declaration or false
            end
        end
        parts[#parts+1]=piece
        references(piece,request)
    end
    for symbol in pairs(needed) do
        assert(installed[symbol.name]~=nil,"provider did not define "..symbol.id)
        S.programName(installed,symbol)
    end
    return D.compose(book,unpack(parts))
end
return M
