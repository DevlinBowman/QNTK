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

local function definitions()
    return setmetatable({symbols={},fragments={},ids={}},{__index=Group})
end

local zoneFields = {
    owner = true, accepts = true, exclusive = true, capacity = true, visibility = true,
    grid = true, requires = true, export = true,
}

local function register(group,symbol,fragment)
    assert(not group.ids[symbol.id],"duplicate definition "..symbol.id)
    group.ids[symbol.id] = symbol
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

local classify = require("lua.standard.authoring.classification")

function Group:concept(name, spec)
    local symbol, check = classify(name, spec)
    local predicate = R.concept(symbol, {where = check})
    return register(self, symbol, {definitions = {predicate}})
end

local properties = require("lua.standard.authoring.properties")

function Group:thing(name, checks)
    if checks == nil then checks = {} end
    checks = require("lua.symbol").snapshot(checks)
    local fields = properties.declare(self, name, checks)
    local fragment = {properties = checks}
    local symbol = require("lua.standard.authoring.models").bind(name, fields, fragment)
    local predicate = R.concept(symbol, {
        where = function(subject) return a.get(subject, symbol.id) end,
    })
    fragment.fields = {{symbol.id, "bool", false}}
    fragment.definitions = {predicate}
    return register(self, symbol, fragment)
end

function Group:instance(symbol, id, values)
    assert(S.is(symbol, "Concept") and symbol.classification == "Thing", "expected a Thing")
    assert(self.ids[symbol.id] == symbol and symbol.instance, "expected a Thing from this group")
    return symbol:instance(id, values)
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
    require("lua.standard.authoring.named").participants(fragment, spec)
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
        assert(zoneFields[key], name .. " unknown zone field " .. tostring(key))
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
    require("lua.standard.authoring.named").zone(symbol, fragment, spec)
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

function Group:creation()
    return require("lua.standard.authoring.models").creation(self)
end

function Group:library()
    return D.compose({},unpackValues(self.fragments))
end

function Group:declare(graph)
    for index,symbol in ipairs(self.symbols) do
        graph:declare(symbol)
        local fragment=self.fragments[index]
        if fragment.properties then fragment.published = true end
        local predicate=fragment.definitions and fragment.definitions[1]
        if predicate and (predicate.category or symbol.returns) then graph:index(symbol,predicate.body) end
    end
end

-- Stage the ordinary fragments so a late invalid name or option cannot
-- leave an earlier zone installed when the author corrects and retries.
function Group:defineAll(entries)
    local staged = definitions()
    staged.anyEntity = self.anyEntity
    local bound = require("lua.standard.authoring.named").bind(staged, entries)

    for _, symbol in ipairs(staged.symbols) do
        assert(not self.ids[symbol.id], "duplicate definition " .. symbol.id)
    end

    for index, symbol in ipairs(staged.symbols) do
        register(self, symbol, staged.fragments[index])
    end
    self.anyEntity = staged.anyEntity
    return bound
end

local arguments=require("lua.authoring.arguments")
arguments.exports("definitions:",Group,true)
return arguments.call("S.Definitions",definitions)
