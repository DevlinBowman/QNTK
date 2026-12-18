-- Save only numeric overrides in a separate Memoria record. The caller
-- supplies the preset identity and explicitly chooses the receiving visit.
local codec = {MAX_BYTES=16384}

function codec.encode(values)
    local rows = {}
    for path,value in pairs(values) do
        assert(type(path)=="string" and path:match("^[%a_][%w_.]*$"),"invalid path")
        assert(type(value)=="number" and math.abs(value)<math.huge,"invalid value")
        rows[#rows+1] = path.."="..string.format("%.17g",value).."\n"
    end
    table.sort(rows)
    return table.concat(rows)
end

function codec.decode(bytes)
    local values = {}
    for path,number in bytes:gmatch("([%w_.]+)=([^\n]+)\n") do
        values[path] = tonumber(number)
    end
    if codec.encode(values)~=bytes then return nil,"invalid motion preset" end
    return values
end

return function(store,key)
    return store:record(key,codec)
end
