-- Check generated admission and trial paths once their fragment dependencies
-- have been composed. Other recursive procedures retain their own semantics.
local S=require("lua.symbol")
local a=require("lua.author")
local linking=require("lua.standard.composition.linking")

local function verify(definitions,root)
    local seen,path={},{}
    local function walk(name)
        if not definitions[name] then return end
        if name==root and #path>0 then
            error("recursive action question "..table.concat(path," -> ").." -> "..root,0)
        end
        if seen[name] then return end
        seen[name]=true
        path[#path+1]=name
        a.visit(definitions[name].body or {},function(node)
            if node.op=="call" or node.op=="permits" or node.op=="attempt" then walk(S.name(node.name)) end
        end)
        path[#path]=nil
    end
    walk(root)
end

return function(row)
    -- Composition can report direct references without a loaded library.
    -- Native admission also checks the final bodies, routes and reactions.
    row.nonrecursive=true
    return linking.linked(row,function(definitions)
        verify(definitions,row.name)
        return row
    end)
end
