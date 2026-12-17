-- Check the frozen inspection graph before either validation or play.
-- Every reverse row identifies one exact use, even for repeated equal targets.
local sequence=require("lua.sequence")
local M={pageSize=256}

local difference=require("lua.symbol.difference")

local function reverse(nodes,id,row,seen)
    local owner=nodes[row.id]
    local edge=owner and owner.uses[row.index]
    assert(edge and edge.id==id and edge.site==row.site and not seen[edge]
        and not difference(row.details,edge.details),"invalid reverse use of "..id)
    seen[edge]=true
end

local function pages(records,id,seen)
    local users=records.SymbolUsers
    local first=assert(users["1."..id],"missing reverse uses for "..id)
    local total=first.total
    local count=math.max(1,math.ceil(total/M.pageSize))
    for i=1,count do
        local page=users[i.."."..id]
        local size=math.min(M.pageSize,total-(i-1)*M.pageSize)
        assert(page and page.pages==count and page.total==total and #page==size,
            "invalid reverse use page for "..id)
        for j=1,size do reverse(records.Symbol,id,page[j],seen) end
    end
    return count
end

local literals=require("lua.symbol.literals")
local function applications(nodes,node)
    local apps=node.applications
    local declared={}
    for _,edge in ipairs(node.uses) do
        local site=edge.details and edge.details.application
        if site then
            local app=assert(apps and apps[site],"unknown application "..site)
            if edge.site==site and edge.details.role=="definition" then
                assert(edge.id==app.definition and not declared[site],"invalid application definition "..site)
                declared[site]=true
            end
        end
    end
    local visited={}
    for site,app in pairs(apps or {}) do
        assert(site==app.site and declared[site],"missing application definition "..site)
        assert(type(app.role)=="string" and app.role~="","invalid application role "..site)
        literals(app.definition,nodes[app.definition].contract,app.values,true)
        local cursor=site
        while cursor and not visited[cursor] do
            visited[cursor]=site
            cursor=assert(apps[cursor],"unknown application parent of "..site).parent
        end
        assert(not cursor or visited[cursor]~=site,"cyclic application parent of "..site)
    end
end

local generatedOwner=require("lua.symbol.program")
local function programs(nodes,owners,definitions,coverage)
    -- A vocabulary export may describe only the fragments indexed so far.
    -- A finished book covers every explicitly owned definition.
    assert(coverage and type(coverage.complete)=="boolean","missing program coverage")
    local count=0
    for _,def in ipairs(definitions) do
        local source=owners[def.name]
        if coverage.complete and def.declaration then assert(source,"missing program owner for "..def.name) end
        if source then
            local expected=def.declaration and def.declaration.id or generatedOwner(def)
            assert(nodes[source.id] and expected==source.id,"invalid program owner for "..def.name)
            count=count+1
        end
    end
    assert(count==coverage.programs,"missing program owner in index")
    for _ in pairs(owners) do count=count-1 end
    assert(count==0,"unexpected program owner")
end

function M.check(book)
    local records=book.records
    if not records or not (records.Symbol or records.SymbolUsers or records.SymbolProgram or records.SymbolCatalog) then return end
    assert(records.SymbolUsers,"missing reverse uses")
    assert(records.SymbolProgram,"missing program owners")
    local nodes=assert(records.Symbol,"missing symbol catalog")
    local seen,count={},0
    for id,node in pairs(nodes) do
        assert(node.id==id and id==node.kind.."."..node.name,"invalid symbol identity "..id)
        count=count+pages(records,id,seen)
    end
    for _ in pairs(records.SymbolUsers) do count=count-1 end
    assert(count==0,"unexpected reverse use page")
    for id,node in pairs(nodes) do
        for _,edge in ipairs(sequence(node.uses,"symbol uses")) do
            assert(seen[edge],"missing reverse use from "..id)
        end
        applications(nodes,node)
    end
    local coverage=records.SymbolCatalog and records.SymbolCatalog.coverage
    programs(nodes,records.SymbolProgram,book.definitions,coverage)
    require("lua.symbol.assembly").check(coverage,nodes,book)
end

return M
