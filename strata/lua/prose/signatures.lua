-- Use the public rulebook's ordered inputs and concepts. The vocabulary
-- supplies spellings, refinements and omitted values.
local C=require("lua.standard.content")
local Grammar=require("lua.prose.grammar")
local M={}

local function signature(def,spec)
    local fields,types,order,inputs={},{},{},{}
    local words={def.name}
    for _,slot in ipairs(def.inputs) do
        local key,kind=slot.name,slot.type
        order[#order+1]=key
        inputs[key]=slot
        fields[key]=kind
        local role=spec.roles and spec.roles[kind] and spec.roles[kind][key]
        local concept=#slot.concepts==1 and slot.concepts[1]
        local known=concept and ((spec.aliases or {})[concept] or (spec.rules or {})[concept])
        types[key]=role or (known and concept) or kind
        words[#words+1]=key.." {"..key.."}"
    end
    return {name=def.name,fields=fields,types=types,order=order,result=def.result,
        generated=table.concat(words," "),inputs=inputs,mayAmend=def.mayAmend,
        produces=def.produces,category=def.category}
end

local function add(grammar,def,config)
    local defaults=config.defaults or {}
    for key in pairs(defaults) do assert(def.fields[key],"unknown default "..def.name.."."..key) end
    for _,form in ipairs(config.forms or {def.generated}) do
        local rule=Grammar.add(grammar,"Action",def.name,form,def.types)
        for _,key in ipairs(def.order) do
            assert(rule.slots[key] or defaults[key]~=nil,"missing slot "..def.name.."."..key)
        end
    end
    def.defaults=defaults
end

function M.derive(grammar,book,spec)
    local defs,events={},{}
    for _,op in ipairs(C.describe(book,{semantics=true,occurrences=true})) do
        if op.kind=="fact" then events[op.name]=op end
        if op.kind=="procedure" and (not spec.actions or spec.actions[op.name]) then
            local def=signature(op,spec)
            add(grammar,def,spec.actions and spec.actions[op.name] or {})
            defs[op.name]=def
        end
    end
    for name in pairs(spec.actions or {}) do
        assert(defs[name],"expected exported procedure "..name)
    end
    return defs,events
end
return M
