-- Traverse dependent inputs in declaration order. Expand one level for a
-- player menu or collect every complete proposal for a full command probe.
local sequence=require("lua.sequence")
local Discovery={}

function Discovery.options(session,actor,input,args)
    if input.values then return sequence(input.values(args),input.name.." values") end
    return session:query_items(actor,input.query,args)
end

local function extend(bindings,name,value)
    local nextInputs={}
    for k,v in pairs(bindings) do nextInputs[k]=v end
    nextInputs[name]=value
    return nextInputs
end

-- resolve owns admission metadata, deferred declarations and waived inputs.
-- A lazy branch freezes its current alternatives until the player expands it.
function Discovery.walk(session,actor,resolve,describe,initial)
    local leaves={}
    local function visit(bindings,data)
        local candidate,input,args=resolve(bindings,data)
        if not input then
            if not describe then leaves[#leaves+1]=candidate end
            return candidate
        end
        local items=Discovery.options(session,actor,input,args)
        if #items==0 then return end
        local function expand()
            local children={}
            for _,value in ipairs(items) do
                local detail=describe and describe(input,value)
                local child=visit(extend(bindings,input.name,value),detail)
                if describe and child then children[#children+1]=child end
            end
            return children
        end
        if not describe then expand() return end
        candidate.expand=expand
        return candidate
    end
    local root=visit({},initial)
    if describe then return root end
    return leaves
end

return Discovery
