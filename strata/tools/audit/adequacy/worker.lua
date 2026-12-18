-- Run a single feature in a fresh LuaJIT process. Substitute one in-memory
-- module before the test loads and distinguish loading errors from assertions.
local file,module=arg[2],arg[3]
local loaded=false
if module then
    local chunk=assert(loadstring(io.read("*a"),"@"..module:gsub("%.","/")..".lua"))
    package.preload[module]=function(...)
        local result=chunk(...)
        loaded=true
        return result
    end
end
arg[0],arg[2],arg[3]=file,nil,nil
local test=assert(loadfile(file))
local function failure(reason)
    local callee=debug.getinfo(2,"f")
    if callee and callee.func==assert then
        local caller=debug.getinfo(3,"Sl")
        local site=("%s:%d: "):format(caller.short_src,caller.currentline)
        local message=tostring(reason)
        if message:sub(1,#site)==site then message=message:sub(#site+1) end
        return "ASSERT "..site..message
    end
    return tostring(reason)
end
local ok,why=xpcall(test,failure)
if not ok then
    -- LuaJIT abbreviates long source paths. Restore only this scenario's
    -- own location so the audit can still verify the exact failing assertion.
    local message=tostring(why)
    local short=debug.getinfo(test,"S").short_src
    if short~=file then
        local first,last=message:find(short..":",1,true)
        if first then message=message:sub(1,first-1)..file..message:sub(last) end
    end
    io.stderr:write(message,"\n")
    os.exit(loaded and 10 or 11)
end
if module and not loaded then os.exit(12) end
