-- Lower the same grid search plan into a source query for authored rules.
-- Cells stay in identity order, even where axes and offsets overlap.
local a = require("lua.author")
local symbol = require("lua.symbol")
local difference = require("lua.symbol.difference")
local sequence = require("lua.sequence")

local function cells(grid,patterns)
    if not patterns then return a.lookup(grid.marker,true) end
    local x,y = a.get(grid.source,grid.x),a.get(grid.source,grid.y)
    local found = a.empty()
    for _,pattern in ipairs(patterns) do
        if grid.registered[pattern] then
            for _,pair in ipairs(pattern.axes) do
                local axis = pair[1]
                local line = a.lookup_pair(axis,a.get(grid.source,axis),grid.marker,true)
                found = a.merge_ids(found,line)
            end
        else
            for _,point in ipairs(pattern.offsets) do
                local col,row = a.add(x,point[1]),a.add(y,point[2])
                local at = a.lookup_pair(grid.x,col,grid.y,row)
                found = a.merge_ids(found,at)
            end
        end
    end
    return a.filter(found,"candidate",a.get(a.var("candidate"),grid.marker))
end

local function choose(grid,spec,plan,code)
    local positive = cells(grid,plan(code,spec.orientation and 1 or nil))
    if not spec.orientation then return {a.assign("cells",positive)} end
    local negative = cells(grid,plan(code,-1))
    if not difference(positive,negative) then
        local valid = a.either(a.eq(spec.orientation,1),a.eq(spec.orientation,-1))
        return {a.when(valid,{a.assign("cells",positive)})}
    end
    return {
        a.when(a.eq(spec.orientation,1),{a.assign("cells",positive)}),
        a.when(a.eq(spec.orientation,-1),{a.assign("cells",negative)}),
    }
end

return function(grid,spec,plan)
    local steps = {a.let("cells",a.lookup(grid.marker,true))}
    if spec.selector then
        steps[#steps+1] = a.let("selector",spec.selector)
        for code in ipairs(sequence(spec.items,"search alternatives")) do
            steps[#steps+1] = a.when(a.eq(a.var("selector"),code),choose(grid,spec,plan,code))
        end
    else
        assert(not spec.items,"search alternatives require a selector")
        for _,step in ipairs(choose(grid,spec,plan)) do steps[#steps+1]=step end
    end
    if spec.when~=nil then
        steps[1] = a.assign("cells",a.lookup(grid.marker,true))
        steps = {a.let("cells",a.empty()),a.when(spec.when,steps)}
    end
    steps[#steps+1] = a.finish(a.var("cells"))
    return {kind="query",name=symbol.name(spec.query,"Query"),params="source:ref",
        declaration=symbol.is(spec.query) and spec.query or nil,result="list",body=steps}
end
