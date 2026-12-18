-- Recheck an offered identity against the current candidates before recovering
-- a live reference for either a required selection or a custom fallback.
local a=require("lua.author")
return function(name,items,apply)
    local pool,pick,valid=a.var(name..".pool"),a.var(name..".pick"),a.var(name..".valid")
    local subject=a.recover(pick)
    local check={a.assign(name..".valid",a.contains(pool,subject))}
    if apply then check[#check+1]=a.when(valid,apply(subject)) end
    return {a.assign(name..".pool",items),a.when(a.exists(pick),check)}
end
