-- Use one typed accumulator for event windows and live entity selections.
local a=require("lua.author")
local function accumulate(method,position,value)
    local result=a.var("result")
    if method=="count" then return a.assign("result",a.add(result,1)) end
    if method=="first" then return a.when(a.eq(result,a.opening()),{a.assign("result",(assert(position,"expected event position")))}) end
    if method=="last" then return a.assign("result",(assert(position,"expected event position"))) end
    if method=="sum" then return a.assign("result",a.add(result,assert(value))) end
    if method=="distinct" then
        return a.when(a.negate(a.contains(result,assert(value))),{
            a.assign("result",a.append(result,value)),
        })
    end
    error("unknown reduction "..tostring(method))
end

return function(name,params,method,iterate,matches,value,position,seed)
    local event=method=="first" or method=="last"
    local kind=event and "event" or method=="distinct" and "list" or "int"
    local initial=seed or event and a.opening() or kind=="list" and a.empty() or 0
    if matches==nil then matches=true end
    local collect=accumulate(method,position,value)
    return {kind="query",name=name,params=params,result=kind,body={
        a.let("result",initial),
        iterate({a.when(matches,{collect})}),
        a.finish(a.var("result")),
    }}
end
