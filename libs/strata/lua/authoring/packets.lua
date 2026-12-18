-- Preserve each executed group of checked outputs at its original control-flow
-- position. Direct linked calls and facts already carry their own opening.
local application=require("lua.symbol.application")
local Symbol=require("lua.symbol")

local function site(records,owner,step)
    -- Standalone fragments have no published owner or callable use index.
    if not owner or type(step)~="table" then return end
    if not step.applicationFields and not (step.undertaking and step.applicationSite) then return end
    local use=step.sourceUse
    local app=application.origin(records,step,use and use.index)
    if step.undertaking then
        assert(app and app.owner==owner,"unverified undertaking site")
        return app.site
    end
    if not app or app.owner~=owner then return end
    -- The outermost checked output has a nominal slot. Inputs use scalar
    -- paths or edge indices and cannot start a second undertaking.
    for i=#step.applicationFields,1,-1 do
        local slot=step.applicationFields[i].index
        if Symbol.bound(slot) then return app.site,slot end
    end
end

local function lastOutput(records,owner,steps,first,key,slot)
    local seen={[slot]=true}
    for i=first+1,#steps do
        if type(steps[i])=="table" and steps[i].undertaking then return i-1 end
        local nextKey,output=site(records,owner,steps[i])
        if nextKey~=key or seen[output] then return i-1 end
        seen[output]=true
    end
    return #steps
end

-- The author walker supplies each actual sequence, including those inside
-- expressions. This pass only decides which adjacent outputs share an opening.
return function(records,item)
    local program=item and records and records.SymbolProgram and records.SymbolProgram[item.name]
    local owner=program and program.id
    return function(steps,first)
        local step=steps[first]
        if type(step)~="table" then return end
        local key,slot=site(records,owner,step)
        if step.undertaking then return first,key end
        if not key then return end
        local last=lastOutput(records,owner,steps,first,key,slot)
        if last==first and step.sourceUse and application.direct(step) then return end
        return last,key
    end
end
