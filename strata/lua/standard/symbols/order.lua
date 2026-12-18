-- Give declaration traversal and structured results the same deterministic
-- order for array positions and named members.
return function(t)
    local keys={}
    for k in pairs(t) do
        assert(type(k)=="string" or type(k)=="number","expected a named field or index")
        keys[#keys+1]=k
    end
    table.sort(keys,function(a,b)
        if type(a)==type(b) then return a<b end
        return type(a)=="number"
    end)
    return keys
end
