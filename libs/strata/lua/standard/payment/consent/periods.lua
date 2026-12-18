-- Bind private consent to the supplier and visit that offered each scoped
-- charge. A direct method choice rechecks only the selected alternative.
local a=require("lua.author")
local M={}

function M.terms(terms)
    local periods={}
    for _,term in ipairs(terms) do
        if term.boundary then
            periods[#periods+1]={supplier=term.supplier,boundary=term.boundary}
        end
    end
    return periods
end

function M.options(options,spec)
    local periods={}
    for i,option in ipairs(options) do
        for _,item in ipairs(option.periods) do
            periods[#periods+1]={supplier=item.supplier,boundary=item.boundary,
                method=spec.methods and spec.methods[i],available=option.allowed,
                selected=spec.choice and a.eq(spec.choice,i)}
        end
    end
    return periods
end

local function offered(item,pool)
    if pool then return a.contains(pool,item.method) end
    if item.selected then return a.both(item.selected,item.available) end
    if item.available==nil then return true end
    return item.available
end

function M.bind(plan,steps,commit,pool,ready)
    for i,item in ipairs(plan.periods or {}) do
        local key="consent."..i
        local supplier=a.some_ref(item.supplier)
        local opening=item.boundary(item.supplier)
        steps[#steps+1]=a.let(key..".subject",a.no_ref())
        steps[#steps+1]=a.let(key..".visit",a.opening())
        local eligible=offered(item,pool)
        if ready then eligible=a.both(ready,eligible) end
        steps[#steps+1]=a.when(eligible,{
            a.assign(key..".subject",supplier),a.assign(key..".visit",opening),
        })
        local check={
            a.guard(a.eq(a.var(key..".subject"),supplier),"allowance supplier changed"),
            a.guard(a.eq(a.var(key..".visit"),opening),"allowance expired"),
        }
        local selected=pool and a.eq(a.var("selected"),item.method) or offered(item)
        commit[#commit+1]=a.when(selected,check)
    end
end

return M
