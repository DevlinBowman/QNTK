-- Lower authored outcome expressions into reusable procedures and queries.
-- One installation shares a consequence index and emits each adapter once.
local sequence=require("lua.sequence")
local D=require("lua.standard.definition")
local a=require("lua.author")
local consequences=require("lua.standard.consequences")
local adapters=require("lua.standard.outcomes.compilation.adapters")
local unpackValues=table.unpack or rawget(_G,"unpack")

-- Copy only changed paths. Game-specific edits can transform the ordinary
-- inner call before installation and the original author data stays reusable.
local function rewrite(list,lower)
    if not list then return end
    local result=list
    for i,token in ipairs(sequence(list,"ability expressions")) do
        if type(token)=="table" then
            local inputs,steps=rewrite(token.inputs,lower),rewrite(token.steps,lower)
            local changed=token
            local create=adapters[token.op]
            if create then
                changed=lower(create,token,inputs)
            elseif inputs~=token.inputs or steps~=token.steps then
                changed={}
                for k,v in pairs(token) do changed[k]=v end
                changed.inputs,changed.steps=inputs,steps
            end
            if token~=changed then
                if result==list then
                    result={}
                    for j,v in pairs(list) do result[j]=v end
                end
                result[i]=changed
            end
        end
    end
    return result
end

return function(book,definitions)
    local index
    local function lower(create,node,inputs)
        index=index or consequences.index(book)
        local definition, args, source = create(index, node, inputs)
        local name=definition.name
        local existing=index.definitions[name]
        if existing then
            assert(existing.measurement,"reserved measurement name "..name)
        else
            local def=D.export(definition)
            def.measurement = source or true
            definitions[#definitions+1]=def
            index.definitions[name]=def
        end
        return a.invoke(name,unpackValues(args))
    end
    return function(body) return rewrite(body,lower) end
end
