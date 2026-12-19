-- Compile symbolic declarations into ordinary rulebook fragments as they are
-- authored. Both execution and catalog inspection use the same declarations.
local unpackValues=table.unpack or rawget(_G,"unpack")
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local membership=require("lua.standard.membership.define")
local participants=require("lua.standard.participants.roster")
local a=require("lua.author")
local Group={}

local function register(group,symbol,fragment)
    assert(not group.ids[symbol.id],"duplicate definition "..symbol.id)
    group.ids[symbol.id]=true
    group.symbols[#group.symbols+1]=symbol
    group.fragments[#group.fragments+1]=fragment
    return symbol
end

function Group:field(name,kind,initial,options)
    options=options or {}
    for key in pairs(options) do
        assert(key=="visibility" or key=="claim" or key=="requires","unsupported field option "..key)
    end
    local row={name,kind,initial,claim=options.claim,requires=options.requires}
    local symbol=S.define("Field",name,{type=kind,initial=initial,visibility=options.visibility,
        claim=options.claim,requires=options.requires})
    return register(self,symbol,{fields={row},expose={[name]=options.visibility}})
end

function Group:concept(name,spec)
    local symbol=S.define("Concept",name,{extends=spec.extends,inputs=spec.inputs})
    local predicate=R.concept(symbol,{where=assert(spec.where,"expected concept predicate")})
    return register(self,symbol,{definitions={predicate}})
end

function Group:relation(name,spec)
    local field,where=spec.field,spec.where
    local contract={from=spec.from,to=spec.to}
    if field then
        assert(not where and S.is(field,"Field") and field.type=="ref","expected one reference field or predicate")
        contract.field=field
        contract.members=S.define("Query",name..".members",{inputs={spec.from},result=spec.to,returns="list"})
        where=function(origin,subject) return a.eq(origin,a.get(subject,field)) end
    end
    local symbol=S.define("Relation",name,contract)
    local predicate=R.relation(symbol,{where=assert(where,"expected relation predicate")})
    if field then
        local origin=a.arg("origin")
        local pool=require("lua.standard.collections").related(field,origin)
        local members=a.filter(pool,"related",spec.to(a.var("related")))
        local query=D.guarded_query(symbol.members,"origin:ref","list",spec.from(origin),members,a.empty())
        register(self,symbol.members,{definitions={query}})
    end
    return register(self,symbol,{definitions={predicate}})
end

function Group:participants(name,spec)
    local fragment=participants.define(name,spec)
    register(self,fragment.members,{})
    return register(self,fragment.member,fragment),fragment.members
end

-- A zone's name is also its storage key. Use this same handle with get,
-- has_member and collection transfers. Visibility is a projection policy.
function Group:zone(name,spec)
    assert(S.is(spec.owner,"Concept") and S.is(spec.accepts,"Concept"),"expected zone owner and member concepts")
    local options={field=name}
    for key,value in pairs(spec) do
        assert(key~="field","a symbolic zone owns its storage key")
        options[key]=value
    end
    local fragment=membership.zone(name,options)
    local function operation(key,inputs,result)
        local call=fragment.calls[key]
        call.declaration=S.define("Query",call.name,{inputs=inputs,result=result,params=call.params,returns=call.result})
        return call.declaration
    end
    local symbol=S.define("Zone",name,{owner=spec.owner,accepts=spec.accepts,
        entered=fragment.entered,left=fragment.left,slot=fragment.slot,
        grid=fragment.grid and {name=fragment.grid.name},
        add=fragment.calls.add.declaration,
        remove=fragment.calls.remove.declaration,
        members=operation("members",{spec.owner},spec.accepts),
        owners=operation("owners",{spec.accepts},spec.owner),
        assigned=operation("assigned",{spec.accepts}),
        contains=operation("contains",{spec.owner,spec.accepts}),
        visibility=spec.visibility,exclusive=fragment.exclusive,capacity=fragment.capacity})
    return register(self,symbol,fragment)
end

-- A shared arena has addressable cells and indexed occupants. Defer the
-- geometry to match setup so the same declarations work at different sizes.
function Group:gridZone(name,spec)
    local zone=require("lua.standard.membership.grid").define(self,name,spec)
    return register(self,zone,{})
end

function Group:query(name,params,result,value,options)
    options=options or {}
    for key in pairs(options) do assert(key=="public","unsupported query option "..key) end
    local public=options.public
    local symbol=S.define("Query",name,{params=params,returns=result,public=public})
    return register(self,symbol,{definitions={D.expose(D.query(symbol,params,result,value),public)}})
end

-- Actor views never accept another owner's identity from the caller.
function Group:viewerList(name,zone)
    assert(S.is(zone,"Zone") and zone.owner,"expected an owned zone")
    local symbol=S.define("Query",name,{zone=zone,result=zone.accepts})
    return register(self,symbol,{definitions={D.query(symbol,"","list",zone.members(a.actor()))}})
end

function Group:library()
    return D.compose({},unpackValues(self.fragments))
end

function Group:declare(graph)
    for index,symbol in ipairs(self.symbols) do
        graph:declare(symbol)
        local fragment=self.fragments[index]
        local predicate=fragment.definitions and fragment.definitions[1]
        if predicate and (predicate.category or symbol.returns) then graph:index(symbol,predicate.body) end
    end
end

local arguments=require("lua.authoring.arguments")
arguments.exports("definitions:",Group,true)
local function definitions()
    return setmetatable({symbols={},fragments={},ids={}},{__index=Group})
end
return arguments.call("S.Definitions",definitions)
