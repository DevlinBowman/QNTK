-- Recognize rows shared by the same provider across fragments. Independently
-- declared rows with the same name still go through normal collision checks.
local owners=setmetatable({},{__mode="k"})
local M={}

function M.mark(owner,row)
    owners[row]=owner
    return row
end

function M.shared(row) return owners[row]~=nil end

function M.append(defs,seen,row)
    local owner=owners[row]
    if owner then
        if seen[row.name]==owner then return end
        seen[row.name]=owner
    end
    defs[#defs+1]=row
end

function M.record(target,collection,key,row)
    local previous=target[key]
    if previous and owners[row] and owners[previous]==owners[row] then return end
    assert(not previous,"duplicate record "..collection.."."..key)
    target[key]=row
end

return M
