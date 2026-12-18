-- Enumerate complete assignments for tiny games. Each branch lists only
-- choices that lead to at least one leaf, in first appearance order.
local function enumerate(slots,at,used)
    local node={choices={},branches={}}
    if at>#slots then return node end
    for _,item in ipairs(slots[at]) do
        if not used[item] and not node.branches[item] then
            used[item]=true
            local rest=enumerate(slots,at+1,used)
            used[item]=nil
            if rest then
                node.choices[#node.choices+1]=item
                node.branches[item]=rest
            end
        end
    end
    if #node.choices>0 then return node end
end

return function(reserved,...)
    local slots,used={},{}
    for _,item in ipairs(reserved) do used[item]=true end
    for _,demand in ipairs({...}) do
        if demand.count<0 or demand.count>#demand.items then return nil end
        for i=1,demand.count do slots[#slots+1]=demand.items end
    end
    return enumerate(slots,1,used)
end
