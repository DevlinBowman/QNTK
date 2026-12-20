-- Resolve authored links once, recording their exact use sites in both directions.
-- The regular native record API freezes the result alongside the executable game.
local sequence=require("lua.sequence")
local ordered=require("lua.standard.symbols.order")

local application=require("lua.symbol.application")
local dependencies=require("lua.standard.symbols.dependencies")
local transaction=require("lua.standard.symbols.transaction")
local Catalog={provide=dependencies.provide,resolve=dependencies.resolve}
Catalog.declare=require("lua.standard.symbols.declaration")

-- Publish unused definitions too. Skip non-symbol data and visit grouped
-- declarations in a deterministic order independent of Lua table iteration.
function Catalog:declareAll(...)
    for _,entries in ipairs(require("lua.authoring.arguments").pack("declaration groups",...)) do
        for _,key in ipairs(ordered(entries)) do
            if self.api.is(entries[key]) then self:declare(entries[key]) end
        end
    end
end

-- Inspect the assembled book after expansion so generated guards and
-- commands participate in the same graph as authored declarations.
local programs=require("lua.standard.symbols.programs")
Catalog.programs,Catalog.index=programs.programs,programs.index

local applications=require("lua.standard.symbols.applications")
local fields=require("lua.standard.symbols.fields")
function Catalog:use(owner,site,target,details)
    assert(self.ids[owner.id]==owner,"undeclared owner "..tostring(owner))
    self:declare(target)
    details=applications.details(self,owner,site,details)
    local to,from=self.nodes[owner.id].uses,self.users[target.id]
    if self.expanding then
        transaction.append(self.expanding,to)
        transaction.append(self.expanding,from)
    end
    to[#to+1]={id=target.id,site=site,details=details}
    local pending=self.declaring
    if pending and not pending.lengths[from] then pending.lengths[from]=#from end
    from[#from+1]={id=owner.id,index=#to,site=site,details=details}
    return target.name
end

-- A binding or an authored call already accounts for its generated use.
-- Only that operation and target pair should be skipped during expansion.
local function accounted(graph,owner,op,target)
    local seen=graph.indexed[owner] or {}
    graph.indexed[owner]=seen
    seen[op.."."..target.id]=true
end

-- Preserve list order and produce deterministic paths for keyed contracts.
function Catalog:lower(owner,value,site,scope,visiting)
    if type(value)~="table" then return value end
    if self.api.is(value) then return dependencies.link(self,owner,site,value,scope) end
    if self.api.bound(value) then
        assert(scope,owner.id.."."..site.." has no binding scope")
        return scope:read(value,site)
    end
    if scope and value.op=="application_value" then
        local operand=applications.read(scope,value,site,visiting)
        fields.lower(scope,site,value,operand)
        return operand
    end
    if scope and value.op=="call" and self.api.is(value.name) then
        for i,subject in ipairs(value.inputs or {}) do
            local expected=value.name.inputs and value.name.inputs[i]
            if expected and self.api.bound(subject) then
                scope:check(subject,expected,site.."."..value.name.name.."["..i.."]")
            end
        end
    end
    local result={}
    if scope and value.op and self.api.is(value.name) then
        accounted(self,owner,value.op,value.name)
        -- The use graph records a dependency, but a lowered fragment may
        -- be installed separately. Preserve program identity until admission.
        if self.api.addressesProgram(value) then result.programOwner=value.name end
    end
    local selection
    if scope and value.op=="call" and value.selection then
        local calls=require("lua.standard.selection.calls")
        value=calls.contextualize(value,scope.selection)
        selection=calls.link(self,owner,value,site)
    end
    visiting=visiting or {}
    assert(not visiting[value],"cyclic data at "..owner.id.."."..site)
    visiting[value]=true
    for _,key in ipairs(ordered(value)) do
        local path=site=="" and tostring(key) or site.."."..key
        if key=="sourceUse" and scope and value.op then
            assert(fields.verified(value),"unverified application link at "..site)
            result.sourceUse=self.api.snapshot(value.sourceUse)
        elseif key=="applicationFields" and scope and value.op then
            -- Reuse the original references. Relinking them would create
            -- new edges for declarations already recorded on the owner.
            result[key]=self.api.snapshot(value[key])
        elseif key=="programOwner" and scope then
            -- The helper already has a native key. Its owner is checked
            -- and indexed when the complete book supplies both programs.
            result[key]=value[key]
        elseif key=="constant" and scope and value.op and self.api.is(value.constant) then
            -- The final instruction must read the same declaration, even
            -- after a scoped expression is installed in a different book.
            accounted(self,owner,"constant."..value.property,value.constant)
            self:use(owner,path,value.constant,{property=value.property})
            result.constant=value.constant
        elseif key=="member" and scope and self.api.is(value.member) and self.api.replacement(value) then
            accounted(self,owner,value.op..".replacement",value.member)
            self:use(owner,path,value.member)
            result.member=value.member
        elseif key=="name" and scope and application.direct(value) and self.api.is(value.name) then
            result.name=dependencies.link(self,owner,path,value.name,scope,result)
        elseif key=="payment" and scope and value.op=="call" then
            result[key]=require("lua.standard.payment.offers.registration").register(self,value,owner,path)
        elseif key=="selection" and selection then result[key]=selection
        else result[key]=self:lower(owner,value[key],path,scope,visiting) end
    end
    visiting[value]=nil
    if scope and result.op and (scope.checkedInputs or result.applicationFields) then
        fields.lower(scope,site,value,result)
    end
    return result
end

-- Optional families can be installed after linking their first consumer.
function Catalog:used(symbol)
    assert(self.api.is(symbol),"expected a declaration")
    local known=self.ids[symbol.id]
    assert(not known or known==symbol,"foreign definition "..symbol.id)
    return known~=nil and #self.users[symbol.id]>0
end

-- Finish game declarations before linking uses. Iterate by stable code so
-- the order in which a game defined its Things never sets record order.
local function includeThings(graph)
    if not graph.thingTypes then return end
    for _,family in ipairs(graph.thingTypes) do
        graph:declareAll(family:items())
    end
    graph.thingsLinked=true
end

function Catalog:scope(owner,selection)
    if not self.thingsLinked then includeThings(self) end
    self:declare(owner)
    local scope=require("lua.standard.symbols.scope")(self,owner,self.nodes[owner.id])
    scope.selection=selection
    return scope
end

function Catalog:action(symbol,spec)
    assert(self.api.is(symbol,"Action"),"expected an Action definition")
    local scope=self:scope(symbol)
    local params,checks={},{}
    for i,input in ipairs(require("lua.sequence")(spec.inputs,"inputs")) do
        assert(self.api.is(input.result,"Concept"),"expected a Concept for "..input.name)
        scope:bind(input)
        params[i]=input.name..":ref"
        accounted(self,symbol,"call",input.result)
        checks[i]={input.name,parameter=input.name,concept=input.result}
    end
    local body={}
    for k,v in pairs(spec) do if k~="inputs" then body[k]=v end end
    assert(not body.params,"symbolic inputs own the signature")
    local linked=scope:lower(body,"action")
    for _,guard in ipairs(sequence(linked.requires or {},"requirements")) do checks[#checks+1]=guard end
    linked.params,linked.requires=table.concat(params," "),checks
    return require("lua.standard.rulebook").action(symbol,linked)
end

local records=require("lua.standard.symbols.records")
function Catalog:records(book)
    if not self.thingsLinked then includeThings(self) end
    return records.publish(records.assembly(self),book)
end

-- For a standalone book, install the filters and prompts discovered
-- while linking targets and effects, then index the completed programs.
function Catalog:compile(book,policy)
    if not self.thingsLinked then includeThings(self) end
    local compose=require("lua.standard.definition").compose
    local selections=require("lua.standard.selection").compile(self,policy)
    local pending=require("lua.standard.selection.pending").library(self.selectors)
    local game=compose(book,selections,pending)
    if self.settlement then
        game=require("lua.standard.pending").include(game,self.settlement)
    end
    if self.costs then game=require("lua.standard.payment.library").install(game,self) end
    local assembly=records.assembly(self)
    game=assembly:resolve(game)
    require("lua.standard.authoring.rule").compile(assembly,game)
    require("lua.standard.authoring.properties").compile(assembly, game)
    return compose(game,{records=records.publish(assembly,game)})
end

require("lua.authoring.arguments").exports("catalog:",Catalog,true)
return function(api,options)
    local policy=options.settlement
    if policy then
        assert(policy.records and policy.records.Pending and policy.records.Pending[policy.name]
            and (policy.respond or policy.drain),"expected a stack or queue settlement")
    end
    return setmetatable({
        settlement=policy,queries={},
        api=api,ids={},indexed={},programOwners={},operations={},nodes={},users={},
        selectors=options.selectors or {},restrictedSelectors=options.selectors~=nil,selections={},
    },{__index=Catalog})
end
