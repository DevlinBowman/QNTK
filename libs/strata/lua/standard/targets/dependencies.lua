-- Group later choices by the earlier bindings they still need. Joining
-- two branches requires one assignment that satisfies both dependencies.
local function group(input,waiting)
    local parents,children,others={},{},{}
    if input.anchor then parents[input.anchor]=true end
    if input.exclude then parents[input.exclude]=true end
    for _,child in ipairs(waiting) do
        if child.parents[input.name] then
            children[#children+1]=child
            for name in pairs(child.parents) do
                if name~=input.name then parents[name]=true end
            end
        else
            others[#others+1]=child
        end
    end
    local node={input=input,parents=parents,children=children}
    table.insert(others,1,node)
    return node,others
end

-- Independent branches need separate witnesses. Only the first binding
-- of each connected group is evaluated before any answers exist.
return function(entities)
    local nodes,waiting={},{}
    for index=#entities,1,-1 do
        local input=entities[index]
        nodes[input.name],waiting=group(input,waiting)
    end
    for _,node in ipairs(waiting) do node.root=true end
    return nodes
end
