-- Validate application arguments against the same schema during expansion
-- and catalog admission. Only the operation name survives expression lowering.
local function expression(value,recorded)
    if type(value)~="table" then return end
    if not recorded then return value.op end
    for key in pairs(value) do if key~="expression" then return end end
    return value.expression
end

local function scalar(kind,value)
    if kind=="integer" then
        return type(value)=="number" and value%1==0 and value>=-2147483648 and value<=2147483647
    end
    return kind==type(value) and (kind=="string" or kind=="boolean")
end

local constrain=require("lua.symbol.constraint")

return function(id,contract,supplied,recorded)
    local schema,allowed=contract.literals or {},contract.expressions or {}
    assert(type(supplied)=="table",id.." expected application values")
    local constraints=contract.literalConstraints or {}
    local values={}
    for key,kind in pairs(schema) do
        local value=supplied[key]
        local omitted=value==nil and contract.optionalLiterals and contract.optionalLiterals[key]==true
        local op=allowed[key] and expression(value,recorded)
        if type(op)=="string" and op~="" then
            values[key]={expression=op}
        elseif not omitted then
            assert(scalar(kind,value),id.."."..key.." expected "..kind)
            if constraints[key] then constrain(constraints[key],value,id.."."..key) end
            values[key]=value
        end
    end
    for key in pairs(supplied) do
        assert(schema[key],id.." unknown literal "..tostring(key))
    end
    return values
end
