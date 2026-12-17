-- Enumerate callable entry points on the documented Lua modules. Report actual
-- parameter names and implementation paths so example links follow the source.
package.path="./?.lua;./?/init.lua;"..package.path
local function write(module,name,fn)
    fn=require("lua.authoring.arguments").declaration(fn)
    local info=debug.getinfo(fn,"Su")
    local params={}
    for i=1,info.nparams do
        local key=assert(debug.getlocal(fn,i))
        if i==1 and key=="self" then
            name=name:gsub("^Engine%.","s:"):gsub("^Player%.","page:")
        else params[#params+1]=key end
    end
    if info.isvararg then params[#params+1]="..." end
    local path=info.source:gsub("^@%./","")
    print(module,name,name.."("..table.concat(params,", ")..")",path,info.linedefined)
end
local function collect(module,prefix,t,parents)
    parents=parents or {}
    if parents[t] then return end
    parents[t]=true
    for key,v in pairs(t) do
        if type(key)=="string" and key~="__index" then
            if type(v)=="function" then
                local id=prefix..key
                if key=="and" or key=="or" then id='a["'..key..'"]' end
                write(module,id,v)
            elseif type(v)=="table" and module=="lua.standard" then
                collect(module,prefix..key..".",v,parents)
            end
        end
    end
    parents[t]=nil
end

for path,alias in pairs({
    ["lua.player"]="Player",["lua.strata"]="Engine",["lua.author"]="a",["lua.standard"]="S",
    ["lua.standard.definition"]="D",["lua.standard.rulebook"]="R",["lua.standard.content"]="C",
    ["lua.prose"]="Prose",
}) do
    collect(path,alias..".",require(path))
end
write("lua.viewer","bind",require("lua.viewer"))
local reader=require("lua.prose").new({definitions={}})
collect("lua.prose","reader:",getmetatable(reader))
