-- Emit a deterministic Lua declaration. Text is always quoted and only
-- trusted library references and binding constructors produce expressions.
local references=require("tools.prose.references")
local function encode(value,depth,reference)
    local t=type(value)
    if t=="number" or t=="boolean" then return tostring(value) end
    if t=="string" then return ("%q"):format(value) end
    local function child(item) return encode(item,depth+1,reference) end
    local name=reference(value,child)
    if name then return name end
    assert(t=="table" and getmetatable(value)==nil,"expected plain declaration")
    local fields,keys={},{}
    for k in pairs(value) do
        if type(k)=="string" then keys[#keys+1]=k
        else assert(k>=1 and k<=#value,"sparse list") end
    end
    table.sort(keys)
    for _,v in ipairs(value) do fields[#fields+1]=child(v) end
    for _,k in ipairs(keys) do
        fields[#fields+1]=("["..child(k).."]="..child(value[k]))
    end
    local flat=table.concat(fields,", ")
    if #flat+depth*2<98 then return "{"..flat.."}" end
    local indent=string.rep("  ",depth)
    local sep="\n"..indent.."  "
    return "{"..sep..table.concat(fields,","..sep).."\n"..indent.."}"
end
return function(value,module)
    local reference,lines=references(module)
    local body=encode(value,0,reference)
    lines[#lines+1]="return "..body
    return table.concat(lines,"\n")
end
