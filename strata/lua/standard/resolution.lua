-- Expose a standalone resolution decision over the same plan used by priority.
local D=require("lua.standard.definition")
local a=require("lua.author")
local compile=require("lua.standard.resolution.plan")

return function(name,spec)
    local query=name..".next"
    local plan=compile(name,spec,query)
    local work=a.var("work")
    local steps={a.let("work",a.invoke(query)),a.guard(a.has_work(work),name..".empty"),unpack(plan.apply(work))}
    local definitions=plan.definitions
    definitions[#definitions+1]=D.procedure(name,"",steps)
    return {definitions=definitions}
end
