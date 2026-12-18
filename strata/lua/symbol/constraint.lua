-- Apply the same scalar restrictions to authored arguments, direct scope
-- bindings and inspected application records during book admission.
return function(rule,value,path)
    if rule.kind=="integer" then
        assert(type(value)=="number" and value%1==0 and value>=rule.minimum and value<=rule.maximum,
            path.." expected an integer from "..rule.minimum.." to "..rule.maximum)
        return value
    end
    assert(rule.kind=="oneOf",path.." unknown literal constraint")
    for _,choice in ipairs(rule.choices) do
        if value==choice then return value end
    end
    error(path.." expected a declared alternative",0)
end
