-- Resolve continuations against the declared graph before emitting programs.
-- Keep return destinations and public branch descriptions on this same plan.
local sequence=require("lua.sequence")
local P={}
local allowed={when=true,to=true,before=true,defer=true,resume=true,label=true,cause=true}

local function edge(layout,source,to)
    local destination=assert(layout.index[to],"unknown clock destination "..tostring(to))
    for _,from in ipairs(destination.from or {}) do
        if from==source then return end
    end
    error("illegal clock edge "..source.." to "..to)
end

local function validate(layout,source,branch)
    for key in pairs(branch) do assert(allowed[key],"unexpected branch field "..key) end
    if branch.label~=nil then
        assert(type(branch.label)=="string" and #branch.label>0,"invalid clock branch label")
    end
    if branch.resume~=nil then
        assert(branch.resume==true and not branch.to and not branch.defer,"ambiguous clock return")
        layout.returns[source]=true
    else
        edge(layout,source,branch.to)
    end
    if branch.defer then
        local path=branch.defer
        for key in pairs(path) do assert(key=="at" or key=="to","unexpected return field "..key) end
        assert(layout.index[path.at],"unknown return stage")
        edge(layout,path.at,path.to)
        layout.targets[path.to]=true
        layout.exits[path.at]=true
    end
end

local function plan(layout,stage,spec)
    local branches,common={spec},{}
    if spec.branches then
        for key in pairs(spec) do assert(key=="branches" or key=="before","unexpected continuation field "..key) end
        branches=sequence(spec.branches,"clock branches")
        common=sequence(spec.before or {},"transition steps")
    end
    assert(#branches>0,"empty clock branches")
    for i,branch in ipairs(branches) do
        validate(layout,stage.name,branch)
        if i==#branches then
            assert(branch.when==nil,"expected a final clock fallback")
        else
            assert(branch.when~=nil or branch.resume,"unconditional branch must be last")
        end
    end
    return {branches=branches,common=common}
end

function P.build(layout)
    layout.returns,layout.targets,layout.exits={},{},{}
    for _,stage in ipairs(layout.stages) do
        for _,policy in ipairs({"automatic","released","manual"}) do
            local spec=stage[policy]
            if type(spec)=="table" then
                stage.plan=plan(layout,stage,spec)
                stage.plan.policy=policy
            end
        end
    end
    for at in pairs(layout.exits) do assert(layout.returns[at],"missing resume branch at "..at) end
    for at in pairs(layout.returns) do assert(layout.exits[at],"unreachable resume branch at "..at) end
end

return P
