-- Project real layout parents, retained callers and nested data keys into
-- an open branch. Send only display names and keep destinations on the host.
local Layout = require("inspector.inspection.layout")
local Tree = {}
local Motions = require("inspector.inspection.motions")
local roots = {motions="Motion",runtime="Runtime",strata="Strata",trace="Trace"}

local function uiBranch(report,node)
    local steps,byPath = {},{}
    for _,item in ipairs(report.nodes) do byPath[item.path]=item end
    local current = byPath[node]
    while current and #steps<64 do
        local name = current.parent and Layout.name(current) or "UI"
        if current.parent then name=tostring(name).." · "..current.kind end
        table.insert(steps,1,{name=name,path=current.path,entity=current.values.entity})
        current = byPath[current.parent]
    end
    return steps
end

local function add(steps,route,key,label,id,kind)
    local path = {}
    for i,part in ipairs(route) do path[i]=part end
    path[#path+1]=key
    steps[#steps+1]={name=label,route=path,entity=id,kind=kind}
    return path
end

local function dataBranch(tab,path,rows)
    local steps = {{name=roots[tab],route={}}}
    local route = {}
    for i,key in ipairs(path) do
        local chain = rows.chain
        if chain and i==chain.first then
            for _,call in ipairs(chain) do
                route = add(steps,route,call.position,call.name,call.subject,call.kind)
            end
        elseif not chain or i<chain.first or i>chain.last then
            local id = tab=="strata" and i==2 and path[1]=="Objects" and key or nil
            local name = id and ("Object #"..id) or key==true and "Changes" or tostring(key)
            if tab=="motions" then name=Motions.title(name) end
            if id and rows.objectLabel then name=name.." · "..rows.objectLabel end
            route = add(steps,route,key,name,id)
        end
    end
    return steps
end

function Tree.build(tab,cursor,rows,report)
    local steps
    if tab=="ui" then steps=uiBranch(report,cursor.node)
    else steps=dataBranch(tab,cursor.path,rows) end
    local names,kinds = {},{}
    for i,step in ipairs(steps) do
        names[i],kinds[i] = step.name:sub(1,120),step.kind
    end
    rows.report.tree,rows.report.kinds = names,kinds
    return steps
end

return Tree
