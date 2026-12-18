-- Record which LuaJIT functions each clean CTest scenario actually enters.
-- Index the same prototypes offline so completely unloaded files still count.
local util=require("jit.util")
local function key(info)
    local source=info.source:match("^@%./(lua/.*%.lua)$") or info.source:match("^@(lua/.*%.lua)$")
    if not source then return end
    return table.concat({source,info.linedefined,info.lastlinedefined,info.bytecodes},":")
end

local function catalog(fn)
    local info=util.funcinfo(fn)
    print(assert(key(info)))
    for i=1,info.gcconsts do
        local child=util.funck(fn,-i)
        if type(child)=="proto" then catalog(child) end
    end
end

local inventory=arg[1]=="--catalog"
if inventory then table.remove(arg,1) end
local directory=table.remove(arg,1)
local function chunk(source)
    local file=io.open(directory.."/instrumented/"..source,"r")
    if not file then return end
    local code=file:read("*a")
    file:close()
    return assert(loadstring(code,"@./"..source))
end

if inventory then
    for i=1,#arg do catalog(assert(chunk(arg[i]))) end
    return
end

-- Resolve only the measured library. Keep the original chunk name because
-- bindings locate their public header relative to their Lua source.
table.insert(package.loaders,2,function(module)
    local source=module:gsub("%.","/")
    if not source:match("^lua/") or source:find("..",1,true) then return end
    return chunk(source..".lua") or chunk(source.."/init.lua")
end)

local edges={}
function __strata_branch(site,value)
    edges[site]=bit.bor(edges[site] or 0,value and 2 or 1)
    return value
end

arg[0]=table.remove(arg,1)
-- A script may have several scenarios with identical trailing flags. Keep
-- argument boundaries and escape path separators. Only the library is shared.
local function component(value)
    return (value:gsub("[^%w_.-]",function(c) return ("%%%02X"):format(c:byte()) end))
end
local parts={component(arg[0])}
for i=2,#arg do parts[#parts+1]=component(arg[i]) end
local test=table.concat(parts,"+")
local called,seen={},setmetatable({},{__mode="k"})
local function enter()
    local fn=debug.getinfo(2,"f").func
    if seen[fn] then return end
    seen[fn]=true
    local info=util.funcinfo(fn)
    if not info.source then return end
    local id=key(info)
    if id then called[id]=true end
end

local run=assert(loadfile(arg[0]))
jit.off()
debug.sethook(enter,"c")
run(unpack(arg,1,#arg))
debug.sethook()
local out=assert(io.open(directory.."/"..test..".hits","w"))
for id in pairs(called) do out:write(id,"\n") end
assert(out:close())
local trace=assert(io.open(directory.."/"..test..".edges","w"))
for site,mask in pairs(edges) do trace:write(site," ",mask,"\n") end
assert(trace:close())
