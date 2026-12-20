-- Admission and reindexing consult the same isolated authored graph.
-- Generated links may extend the authored uses but cannot reassign one.
local difference=require("lua.symbol.difference")
local executable=require("lua.symbol.executable")
local sources=setmetatable({},{__mode="k"})
local M={}

function M.retain(coverage,source,book,programs)
    programs.sealed=true
    sources[coverage]={graph=source,definitions=#book.definitions,rules=#(book.rules or {}),programs=programs}
end

local function published(book)
    local catalog=book.records and book.records.SymbolCatalog
    if not catalog or not catalog.coverage.complete then return end
    return assert(sources[catalog.coverage],"missing authored catalog for transformation")
end

-- Project setup evidence through the exact handles retained for this book.
-- The visitor stays inside Strata and the authored graph remains private.
function M.describe(book, describe)
    local original = published(book)
    local result = {}
    if original then
        for id, symbol in pairs(original.graph.ids) do
            result[id] = describe(symbol)
        end
    end
    return result
end

function M.beforeTransform(book)
    local original=published(book)
    if original then executable.check(original.programs,book) end
end

function M.extending(book,checked)
    local original=published(book)
    if not original then return false end
    if #book.definitions==original.definitions and #book.rules==original.rules
        and #book.routes==#original.programs.routes and not executable.replaced(original.programs,book) then
        return false
    end
    executable.check(original.programs,book,checked)
    return true
end

function M.rebuild(book,publish)
    local original=published(book)
    if original then
        for key,rows in pairs(publish(original.graph,book)) do book.records[key]=rows end
    end
    return book
end

local function agree(owner,field,actual,expected)
    local path=difference(actual,expected)
    if path then error("changed authored "..field.." on "..owner..path,0) end
end

-- Linking appends generated uses. All authored positions, including the
-- binding reads and contribution roles, retain their original meaning.
local function declaration(id,node,authored)
    assert(node,"missing authored declaration "..id)
    agree(id,"contract",node.contract,authored.contract)
    agree(id,"bindings",node.bindings,authored.bindings)
    agree(id,"applications",node.applications,authored.applications)
    for i,edge in ipairs(authored.uses) do
        local path=difference(node.uses[i],edge)
        if path then
            local kind=edge.details and edge.details.application and "application" or "use"
            error("changed authored "..kind.." on "..id..".uses."..i..path,0)
        end
    end
end

function M.check(coverage,nodes,book)
    local original=sources[coverage]
    if not original and not coverage.complete then return end
    assert(original and coverage.complete,"missing authored catalog for admission")
    executable.check(original.programs,book)
    local authored=original.graph.nodes
    for id,node in pairs(authored) do declaration(id,nodes[id],node) end
    for id,node in pairs(nodes) do
        assert(authored[id] or not (node.bindings or node.applications),"unexpected authored data on "..id)
    end
end

return M
