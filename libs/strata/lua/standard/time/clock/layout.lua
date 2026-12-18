-- Expand clock scopes, overlapping stage sets and optional sequential edges
-- once during authoring. The resulting graph still uses a single stage cursor.
local sequence=require("lua.sequence")
local L={}

local function extend(path,label)
    local copy={unpack(path)}
    copy[#copy+1]=label
    return copy
end

local function reserve(layout,key)
    assert(type(key)=="string" and key~="","missing clock name")
    assert(not layout.names[key],"duplicate clock stage or scope "..key)
    layout.names[key]=true
end

local function leaf(layout,item,path)
    local stage={}
    for k,v in pairs(item) do stage[k]=v end
    if stage.code~=nil then
        assert(type(stage.code)=="number" and stage.code%1==0,"expected integer clock code")
        assert(not layout.used[stage.code],"duplicate clock stage code")
        layout.used[stage.code]=true
    end
    for _,policy in ipairs({"automatic","released"}) do
        if stage[policy]~=nil then
            local value=stage[policy]
            assert(type(value)=="table" or type(value)=="string" and #value>0,"invalid clock continuation")
        end
    end
    if stage.manual~=nil then
        assert(type(stage.manual)=="table" and not stage.automatic and not stage.released,"invalid manual continuation")
    end
    assert(not (stage.automatic and stage.released),"ambiguous clock continuation")
    if stage.restart~=nil then
        local index=layout.depth[stage.restart]
        assert(index and path[index]==stage.restart,"restart must name an enclosing scope")
    end
    stage.path=extend(path,item.name)
    for _,scope in ipairs(path) do
        local members=layout.groups[scope]
        members[#members+1]=item.name
    end
    layout.index[item.name]=stage
    layout.stages[#layout.stages+1]=stage
end

local function visit(layout,items,path)
    assert(#sequence(items,"clock stages")>0,"empty clock scope")
    for _,item in ipairs(items) do
        reserve(layout,item.scope or item.name)
        if item.scope then
            for key in pairs(item) do
                assert(key=="scope" or key=="stages","unexpected clock scope field "..key)
            end
            layout.depth[item.scope]=#path+1
            layout.groups[item.scope]={}
            visit(layout,item.stages,extend(path,item.scope))
        else
            assert(not item.stages,"missing clock scope")
            leaf(layout,item,path)
        end
    end
end

local function expand(layout,selectors)
    local result,seen={},{}
    for _,key in ipairs(sequence(selectors,"clock selectors")) do
        assert(layout.index[key] or layout.groups[key],"unknown clock selector "..tostring(key))
        for _,name in ipairs(layout.groups[key] or {key}) do
            if not seen[name] then
                seen[name]=true
                result[#result+1]=name
            end
        end
    end
    return result
end

-- Sets select leaves or structural scopes. Resolve against the tree alone so
-- that the result never depends on Lua table iteration order.
local function sets(layout,spec)
    local resolved={}
    for key,selectors in pairs(spec.sets or {}) do
        reserve(layout,key)
        local members=expand(layout,selectors)
        assert(#members>0,"empty clock set")
        resolved[key]=members
    end
    for key,members in pairs(resolved) do layout.groups[key]=members end
end

function L.build(spec)
    assert(spec.sequence==nil or type(spec.sequence)=="boolean","invalid clock sequence")
    local layout={names={},index={},groups={},stages={},order={},used={},depth={}}
    visit(layout,spec.stages,{})
    sets(layout,spec)
    for key in pairs(layout.groups) do layout.order[#layout.order+1]=key end
    table.sort(layout.order)
    local nextCode=1
    for i,stage in ipairs(layout.stages) do
        if stage.code==nil then
            while layout.used[nextCode] do nextCode=nextCode+1 end
            stage.code=nextCode
            nextCode=nextCode+1
        end
        stage.groups={}
        if stage.from then
            stage.selectors=stage.from
            stage.from=expand(layout,stage.from)
        elseif spec.sequence and i>1 then stage.from={layout.stages[i-1].name} end
    end
    for _,key in ipairs(layout.order) do
        for _,name in ipairs(layout.groups[key]) do layout.index[name].groups[key]=true end
    end
    return layout
end
return L
