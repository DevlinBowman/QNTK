-- Compare setup evidence without treating different nominal handles as
-- interchangeable. Build a diagnostic path only when a difference exists.
local S=require("lua.symbol")

local function difference(actual,expected,seen)
    if rawequal(actual,expected) then return end
    if type(expected)~="table" or type(actual)~="table" then return "" end
    if S.is(expected) or S.bound(expected) or S.is(actual) or S.bound(actual) then return "" end
    seen=seen or {}
    if seen[expected] then
        if seen[expected]~=actual then return "" end
        return
    end
    seen[expected]=actual
    for key,item in pairs(expected) do
        local path=difference(rawget(actual,key),item,seen)
        if path then return "."..tostring(key)..path end
    end
    for key in pairs(actual) do
        if expected[key]==nil then return "."..tostring(key) end
    end
end

return difference
