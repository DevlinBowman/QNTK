-- An instruction returned in a result is an obligation just like one derived
-- from an input. Preserve each position before another builder can discard it.
local S=require("lua.symbol")
local ordered=require("lua.standard.symbols.order")

-- A local binding keeps the producing definition and each slot's identity
-- through snapshots, even when two catalogs reuse the same owner and site.
local function obligation(scope,binding,key)
    local app=scope.node.applications[binding.application]
    local path=scope.owner.id.."."..app.site.."."..key
    local slot=S.binding("output",scope.graph.ids[app.definition])
    local field={index=slot,path=path,key=key,output=true}
    binding.fields[#binding.fields+1]=field
    return field.index
end

-- Stop at instruction roots. Their expansion proof covers the operands
-- and nested steps. Leave ordinary setup values and nominal handles alone.
local function visit(value,path,mark,visiting)
    if type(value)~="table" or S.is(value) or S.bound(value) then return value end
    if value.op then return mark(value,path) end
    assert(not visiting[value],"cyclic result at "..path)
    visiting[value]=true
    local result,changed={},false
    for _,key in ipairs(ordered(value)) do
        result[key]=visit(value[key],path.."."..key,mark,visiting)
        if not rawequal(result[key],value[key]) then changed=true end
    end
    visiting[value]=nil
    if changed then return result end
    return value
end

return function(attach)
    return function(scope,binding,value,label)
        local function mark(token,key)
            return attach(token,scope.owner,obligation(scope,binding,key))
        end
        return visit(value,label,mark,{})
    end
end
