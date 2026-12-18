-- Read the same quantities and ordered modifier layers used for a bill.
-- Only the trusted inspection path returns contributors and consumption claims.
local cost=require("lua.standard.payment.costs.declaration")

local function evaluate(book,s,actor,row,origin,category,explain,target)
    local base,details={},{}
    local context={payer=actor,actor=actor,target=target}
    for _,term in ipairs(row.costs) do
        local resource=book.byName[term.resource]
        base[term.resource]=cost.base(resource,term,context,s)
    end
    for _,resource in ipairs(book.costs) do
        local name=resource.name
        local entry={base=base[name] or 0}
        local layer=book.spec.layers[name]
        entry.amount,entry.contributors,entry.uses=layer.inspect(s,actor,{origin,entry.base,category},explain)
        details[name]=entry
    end
    return details
end

local function public(book,details)
    local costs={}
    for _,resource in ipairs(book.costs) do
        local n=details[resource.name].amount
        if n>0 then
            costs[#costs+1]={resource=resource.name,amount=n,category=resource.category}
        end
    end
    return costs
end

return function(book,spec)
    local api={}
    function api.inspect(s,actor,option,explain,target)
        local row=spec.members.method(s,option)
        assert(row.route,"expected active ability")
        local origin,category=spec.context(s,actor,row,option)
        return evaluate(book,s,actor,row,origin,category,explain,target)
    end

    function api.projection(s,actor)
        local cache,revision={},s:revision()
        return function(row,target)
            if s:revision()~=revision then cache,revision={},s:revision() end
            local origin,category=spec.context(s,actor,row,row)
            local key=row.route.."/"..origin.."/"..(target or 0)
            if not cache[key] then
                local details=evaluate(book,s,actor,row,origin,category,false,target)
                cache[key]=public(book,details)
            end
            return cache[key],origin
        end
    end
    return api
end
