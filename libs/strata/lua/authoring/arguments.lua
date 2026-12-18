-- Check the public call before Lua can discard extra arguments. Inspect
-- each declaration once and keep the original available to API tooling.
local sequence=require("lua.sequence")
local declarations=setmetatable({},{__mode="k"})
local M={}

function M.declaration(fn)
    return declarations[fn] or fn
end

local function bounded(name,fn,limit,receiver,diagnostic)
    return function(...)
        local count=select("#",...)
        if count>limit then
            local why=diagnostic or ("%s has too many arguments (maximum %d, received %d)"):format(
                name,limit-receiver,count-receiver)
            error(why,2)
        end
        return fn(...)
    end
end

local function checked(name,fn,source,receiver,diagnostic)
    if declarations[fn] then return fn end
    local info=debug.getinfo(source,"u")
    if info.isvararg then return fn end
    local limit=math.max(info.nparams,receiver)
    local call=bounded(name,fn,limit,receiver,diagnostic)
    declarations[call]=source
    return call
end

function M.call(name,fn,diagnostic)
    return checked(name,fn,fn,0,diagnostic)
end

function M.method(name,fn)
    return checked(name,fn,fn,1)
end

-- Generated invokers are variadic in Lua. Their executable definition
-- supplies the parameters before the native program has been installed.
function M.invoker(name,fn,parameters)
    return bounded(name,fn,#parameters,0)
end

-- An adapter forwards all arguments to a particular implementation.
function M.forward(name,adapter,implementation)
    return checked(name,adapter,M.declaration(implementation),0)
end

-- Install at the exporting module so direct imports and standard library
-- aliases receive the same function, independent of module load order.
function M.exports(prefix,api,method)
    local aliases={}
    local wrap=method and M.method or M.call
    for key,fn in pairs(api) do
        if type(fn)=="function" then
            aliases[fn]=aliases[fn] or wrap(prefix..key,fn)
            api[key]=aliases[fn]
        end
    end
    return api
end

-- Retain the actual count of a variable argument list until its dense
-- representation has been checked, including an explicit final nil.
function M.pack(label,...)
    return sequence({...},label,select("#",...))
end

return M
