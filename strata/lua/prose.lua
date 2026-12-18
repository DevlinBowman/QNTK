-- Build a reader from an existing game's public API. The host supplies meanings
-- for typed names. Text can select a declared construction but cannot execute Lua.
local signature=require("lua.inputs").signature
local C=require("lua.standard.content")
local a=require("lua.author")
local D=require("lua.standard.definition")
local Grammar=require("lua.prose.grammar")
local Signatures=require("lua.prose.signatures")
local Aliases=require("lua.prose.aliases")
local P={}
-- Give a generic expansion its own formal arguments as the only implicit
-- reference vocabulary. These are symbols, never host-provided entity IDs.
function P.parameters(params)
    local aliases,env={},{}
    for key,kind in signature(params) do
        assert(not env[key],"duplicate argument "..key)
        aliases[kind]=aliases[kind] or {}
        aliases[kind][key]={key}
        env[key]=a.arg(key)
    end
    return aliases,env
end
local Reader={}
Reader.__index=Reader

function P.new(book,spec)
    spec=spec or {}
    local grammar={}
    local defs,events=Signatures.derive(grammar,book,spec)
    for kind,concepts in pairs(spec.rules or {}) do
        assert(kind~="Action","Action must come from the public catalog")
        for _,entry in ipairs(concepts) do
            for i=2,#entry do Grammar.add(grammar,kind,entry[1],entry[i]) end
        end
    end
    local lookup=Aliases.install(grammar,spec.aliases,spec.extra)
    Grammar.validate(grammar)
    return setmetatable({grammar=grammar,api=C.interface(book),actions=defs,events=events,lookup=lookup},Reader)
end

function Reader:evidence(event,stage,input,role)
    return require("lua.standard.authoring.vocabulary.fact_context").bind(self.events[event],stage,input,role)
end

function Reader:consequence(name,event)
    local action=self.actions[name]
    if not action or action.category~="action" then return nil,"expected a public action" end
    for _,possible in ipairs(action.produces) do
        if possible==event then return self.events[event] end
    end
    return nil,name.." has no public consequence "..event
end

function Reader:measurement(name,event,subject)
    local fact,why=self:consequence(name,event)
    if not fact then return nil,why end
    local action=self.actions[name]
    local input=action.inputs[subject]
    return require("lua.standard.consequences").projection(name,event,fact.fields,subject,input and input.type)
end

function Reader:parse(text,kind)
    return Grammar.parse(self.grammar,kind or "Action",text)
end

function Reader:render(node)
    return Grammar.render(self.grammar,node)
end

function Reader:forms(kind)
    local out={}
    for _,rule in ipairs(self.grammar[kind or "Action"] or {}) do out[#out+1]=rule.form end
    table.sort(out)
    return out
end

-- Interpolate named arguments without reading any prose. Reuse the same typed
-- shapes as parsing and accept only a phrase which can be read unambiguously.
function Reader:phrase(name,inputs)
    local def=self.actions[name]
    if not def then return nil,"unknown exported action "..name end
    local node={kind="Action",name=name,slots={}}
    for key,text in pairs(inputs or {}) do
        if not def.types[key] then return nil,"unknown parameter "..key end
        local child,why=self:parse(tostring(text),def.types[key])
        if not child then return nil,why end
        node.slots[key]=child
    end
    local ok,text=pcall(self.render,self,node)
    if not ok then return nil,"no matching form for "..name end
    local parsed,why=self:parse(text)
    if not parsed or parsed.name~=name then return nil,why or "inconsistent spelling" end
    return text
end

local function bound(reader,slot,env)
    if slot.number~=nil then return slot.number,tostring(slot.number) end
    local value=env[slot.name]
    if value~=nil then return value,slot.name end
    return nil,"no binding for "..slot.name.." ("..slot.kind..")"
end

function Reader:call(node,env,resolve)
    local def=self.actions[node.name]
    if not def or node.kind~="Action" then return nil,"expected a published action" end
    local args,labels={},{}
    for _,key in ipairs(def.order) do
        local slot=node.slots[key] or {name=def.defaults[key],kind=def.types[key],implicit=true}
        if slot.name==nil or slot.kind~=def.types[key] then return nil,"invalid slot "..key end
        local value,label=(resolve or bound)(self,slot,env or {},def,key)
        if value==nil then return nil,node.name.."."..key.." — "..tostring(label) end
        local spec=def.inputs[key]
        if not def.mayAmend and type(value)=="number" and spec.type=="int" then
            if spec.minimum and value<spec.minimum then return nil,node.name.."."..key.." minimum "..spec.minimum end
            if spec.maximum and value>spec.maximum then return nil,node.name.."."..key.." maximum "..spec.maximum end
        end
        args[key]=value
        labels[#labels+1]=key.." = "..tostring(label)
    end
    local expression=self.api[node.name](args)
    if def.result~="void" then expression=a.discard(expression) end
    return expression,node.name.." { "..table.concat(labels,", ").." }"
end

function Reader:ability(name,params,text,env)
    local node,why=self:parse(text)
    if not node then return nil,why end
    local step,label=self:call(node,env)
    if not step then return nil,label end
    return D.ability(name,params,{step}),label
end
return P
