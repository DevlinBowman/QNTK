-- Resolve nominal handles against the game's public authoring library.
-- Recreate each local binding once, so every use reads that exact binding.
local S=require("lua.symbol")

local function exports(module)
    local names={}
    if not module then return names end
    for group,values in pairs(require(module)) do
        if type(group)=="string" and type(values)=="table" then
            for key,value in pairs(values) do
                if type(key)=="string" and S.is(value) then
                    local path=("library[%q][%q]"):format(group,key)
                    if not names[value] or path<names[value] then names[value]=path end
                end
            end
        end
    end
    return names
end

return function(module)
    local names,lines,locals=nil,{},{}
    local function reference(value,encode)
        if S.is(value) then
            if not names then
                names=exports(module)
                if module then lines[#lines+1]=("local library=require(%q)"):format(module) end
            end
            assert(names[value],"no public authoring reference for "..value.id)
            return names[value]
        end
        if not S.bound(value) then return end
        if locals[value] then return locals[value] end
        local fields=S.fields(value)
        local result=encode(fields.result)
        fields.result=nil
        local options=encode(fields)
        local name="binding"..#lines
        lines[#lines+1]=('local %s=require("lua.standard.symbols").binding(%q,%s,%s)')
            :format(name,value.name,result,options)
        locals[value]=name
        return name
    end
    return reference,lines
end
