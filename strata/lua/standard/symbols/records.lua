-- Index each book against its own copy of the authored vocabulary. Keep
-- nominal handles intact while isolating all mutable link and record data.
local M={}
local pageSize=require("lua.symbol.links").pageSize
local sources=require("lua.symbol.assembly")
local linked={"ids","nodes","users","indexed","programOwners","operations","selectors","expansions"}

function M.assembly(graph)
    local copy,seen={},{}
    for key,value in pairs(graph) do copy[key]=value end
    for _,key in ipairs(linked) do
        copy[key]=graph.api.snapshot(graph[key],seen)
    end
    return setmetatable(copy,getmetatable(graph))
end

-- A popular definition can have more incoming edges than one native record
-- can hold. Keep each page independently readable by tooling.
local function export(self,book)
    local pages={}
    for id,users in pairs(self.users) do
        local count=math.max(1,math.ceil(#users/pageSize))
        for index=1,count do
            local page={pages=count,total=#users}
            for i=(index-1)*pageSize+1,math.min(index*pageSize,#users) do page[#page+1]=users[i] end
            pages[index.."."..id]=page
        end
    end
    local count=0
    for _ in pairs(self.operations) do count=count+1 end
    local coverage={complete=book~=nil,programs=count}
    return {Symbol=self.nodes,SymbolUsers=pages,SymbolProgram=self.operations,SymbolCatalog={coverage=coverage}}
end

-- Keep executable definitions with the isolated authored graph for setup
-- checks. A new publication derives its own links from the installed programs.
function M.publish(assembly,book)
    if not book then return export(assembly) end
    local source={api=assembly.api,restrictedSelectors=assembly.restrictedSelectors}
    for _,key in ipairs(linked) do source[key]=assembly[key] end
    setmetatable(source,getmetatable(assembly))
    local graph=M.assembly(source)
    local programs=graph:programs(book)
    local records=export(graph,book)
    sources.retain(records.SymbolCatalog.coverage,source,book,programs)
    return records
end

function M.reindex(book)
    return sources.rebuild(book,M.publish)
end

-- Validate incoming programs before a late dependency changes a generated
-- reader. Only the resolved book supplies the next set of program uses.
function M.composed(book)
    local transformations=require("lua.standard.composition.transformations")
    local linking=require("lua.standard.composition.linking")
    local changed=sources.extending(book,transformations.checkInsertion)
    linking.resolve(book)
    if changed then return M.reindex(book) end
    return book
end

return M
