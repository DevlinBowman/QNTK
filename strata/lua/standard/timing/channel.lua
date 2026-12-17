-- A keyed reaction has one payload schema from capture through admission.
-- The scheduler owns routing and appends the receipt that must be settled.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C={}

local inputs=require("lua.inputs")

function C:listen(spec)
    local listener={}
    for k,v in pairs(spec) do listener[k]=v end
    local project=assert(spec.arguments,"expected capture fields")
    listener.arguments=function(item,...)
        local payload=project(item,...)
        return inputs.pack(self.fields,payload,"capture field",{spec.key(item)})
    end
    self.listeners[#self.listeners+1]=listener
end

function C:route(key,name,steps)
    assert(not self.keys[key],"duplicate admission key")
    self.keys[key]=true
    local handler=D.procedure(name,self.signature,steps)
    self.handlers[#self.handlers+1]=handler
    self.routes[#self.routes+1]=D.route(self.family,key,handler.name)
end

return function(name,profile,spec)
    local params=spec.params or ""
    local fields=D.parameters(params)
    local names={}
    for _,field in ipairs(fields) do
        assert(field~="key" and field~="capture" and not names[field],"reserved or duplicate field "..field)
        names[field]=true
    end
    local family="Admit."..name
    local function deliver(read,receipt)
        local args={}
        for i,field in ipairs(fields) do args[i]=read(field) end
        args[#args+1]=receipt
        return {a.dispatch(family,read("key"),unpack(args))}
    end
    return setmetatable({profile=profile,open=spec.open,fact=spec.fact or name.."Captured",
        params="key:int "..params,signature=params.." capture:event",admission=true,
        fields=fields,family=family,deliver=deliver,
        listeners={},handlers={},routes={},keys={}},{__index=C})
end
