-- Present a native cycle in the author's declaration order. Rotation keeps
-- every admitted edge intact while putting the earliest declaration first.
local ffi=require("ffi")

return function(rows,index,order,warn)
    local path,first={},1
    repeat
        local edge=rows[index]
        local name=ffi.string(edge.operation)
        path[#path+1]=name
        if order[name]<order[path[first]] then first=#path end
        index=index+1
    until ffi.string(edge.constraint)==path[1]
    local ordered={}
    for i=0,#path do ordered[i+1]=path[(first+i-1)%#path+1] end
    warn{code="logic.query_cycle",operation=ordered[1],path=ordered,
        message="Queries call back into themselves before any exit can stop the cycle. "..table.concat(ordered," -> "),
        hint="Check concept inheritance and query dependencies for a missing base case."}
    return index
end
