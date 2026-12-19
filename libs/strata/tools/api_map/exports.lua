-- Enumerate callable entry points on the documented Lua modules. Report actual
-- parameter names and implementation paths so example links follow the source.
package.path="./?.lua;./?/init.lua;"..package.path
local original=require("lua.standard.authoring.library")
local surface=require("lua.standard.authoring.surface")
local Std,names=surface.expose(original)
local groups={S="",D="Definition.",R="Rulebook.",C="Content."}

-- Output the direct spelling alongside its canonical path, never a second
-- implementation. Both the directory and code completion use this join.
if arg[1]=="--direct" then
    for path,name in pairs(names) do
        local base,key="S",path
        for prefix,group in pairs(groups) do
            if group~="" and path:sub(1,#group)==group then
                base,key=prefix,path:sub(#group+1)
            end
        end
        local source=Std
        for field in path:gmatch("[^.]+") do source=source[field] end
        assert(Std[name]==source and type(source)=="function",path)
        local scope,purpose,index=surface.scopeOf(path)
        assert(Std[scope][name]==source,path)
        print(base.."."..key,name,path,scope,purpose,index)
    end
    return
end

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
    collect(path,alias..".",alias=="S" and original or require(path))
end
write("lua.viewer","bind",require("lua.viewer"))
local reader=require("lua.prose").new({definitions={}})
collect("lua.prose","reader:",getmetatable(reader))
