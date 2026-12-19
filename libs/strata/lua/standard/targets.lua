-- Turn a game's typed selectors into one target contract shared by declaration,
-- admission, intervention and inspection. Native parameter positions stay private.
local a=require("lua.author")
local Symbols=require("lua.standard.symbols")
local filters=require("lua.standard.selection.filter")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local Context=require("lua.standard.targets.context")
local Plan=require("lua.standard.targets.plan")
local T=require("lua.standard.targets.request")
T.command=require("lua.standard.targets.command")
T.instances=require("lua.standard.targets.instances")
T.action=require("lua.standard.targets.domain").action
T.execute=require("lua.standard.targets.completion").execute
T.possible=require("lua.standard.targets.completion").possible

function T.bind(name,selector,options)
    assert(Symbols.is(selector,"Selector"),"expected a Selector")
    local fields={selector=selector}
    for k,v in pairs(options or {}) do
        assert(k~="selector","reserved selector")
        fields[k]=v
    end
    return Symbols.binding(name,selector.result,fields)
end

local function earlier(scope,ref,expected,site)
    if ref==nil then return end
    local binding=type(ref)=="string" and scope.locals[ref] or ref
    return scope:expect(binding,expected,site)
end

local refinement=require("lua.standard.targets.refinement")
T.refinement=refinement.define

local function selectorFor(item,selectors,linked)
    local spec=item.selector
    if type(spec)=="string" and selectors then spec=selectors[spec] end
    assert(Symbols.is(spec,"Selector") and (not selectors or selectors[spec.name]==spec),
        "unknown target selector "..tostring(item.selector))
    local fields={name=true,anchor=true,exclude=true,selector=true,source=true,result=true}
    if linked and type(item.selector)=="string" then fields.refinement=true end
    for _,key in ipairs(D.parameters(spec.params)) do fields[key]=true end
    local properties=Symbols.bound(item) and require("lua.symbol").fields(item) or item
    for key in pairs(properties) do assert(fields[key],"unsupported target field "..tostring(key)) end
    assert(item.result==nil or item.result==spec.result,"invalid binding type for "..item.name)
    return spec
end

function T.link(scope,item,selectors,refinements)
    if scope.graph and scope.graph.restrictedSelectors then selectors=scope.graph.selectors end
    local spec=selectorFor(item,selectors)
    local binding=Symbols.bound(item) and item or T.bind(item.name,spec)
    local anchor=earlier(scope,item.anchor,spec.anchor,item.name..".anchor")
    local source=earlier(scope,item.source,nil,item.name..".source")
    local exclude=earlier(scope,item.exclude,nil,item.name..".exclude")
    scope:bind(binding)
    local selected,rule=refinement.link(scope,item,spec,selectors,refinements)
    local name=scope.graph:use(scope.owner,"targets."..item.name,selected,
        {phase="declaration",input=item.name,anchor=anchor,policy=rule and rule.policy})
    local linked={name=item.name,selector=name,refinement=rule,anchor=anchor,source=source,exclude=exclude}
    for _,key in ipairs(D.parameters(spec.params)) do
        assert(linked[key]==nil,"reserved selector argument "..key)
        linked[key]=scope:lower(item[key],"targets."..item.name.."."..key)
    end
    return linked
end

local function register(plan,input,kind)
    local key=input.name
    assert(type(key)=="string" and key:match("^[%a_][%w_]*$"),"invalid input name")
    assert(not plan.known[key],"duplicate input "..key)
    plan.known[key]=kind
    plan.inputs[#plan.inputs+1]=input
end

local function entityDependency(plan,ref)
    if ref==nil then return end
    local name=type(ref)=="string" and ref or ref.name
    assert(plan.positions[name] and (type(ref)=="string" or plan.bound[name]==ref),
        "expected an earlier entity target "..tostring(name))
    return name
end

local function add(plan,target,index)
    local spec=selectorFor(target,plan.selectors,true)
    local input={name=target.name,selector=spec.name}
    local rule=target.refinement
    if rule then
        assert(plan.membership,"conditional refinements require filter candidates")
        assert(plan.contextFields[rule.input],"unknown target context "..rule.input)
        input.policy,input.printed=rule.policy,spec.name
        spec=assert(plan.selectors[rule.base],"missing parent filter")
        input.selector=spec.name
        plan.refinements[input.name]=rule
    end
    if spec.anchor then
        assert(target.anchor,"missing anchor for "..spec.name)
        input.anchor=entityDependency(plan,target.anchor)
        local actual=plan.bound[input.anchor].result
        while actual and actual~=spec.anchor do actual=actual.extends end
        assert(actual,spec.name.." requires a previous "..spec.anchor.name)
    else assert(not target.anchor,"unexpected anchor for "..spec.name) end
    if target.exclude then
        assert(not spec.work,"exclusion requires an entity target")
        input.exclude=entityDependency(plan,target.exclude)
    end
    register(plan,input,spec.result.name)
    plan.types[input.name]=spec
    if spec.work then
        input.kind="event"
        input.source=entityDependency(plan,target.source)
        if input.source then plan.dependent=true end
        if spec.pending then
            require("lua.standard.selection.pending").configure(spec,input,target,plan.groups)
        end
        if plan.configure then plan.configure(input,target) end
        plan.fixed[#plan.fixed+1]=input
        plan.events[#plan.events+1]={index=index,slot=plan.listSlot+#plan.fixed,name=input.name,input=input}
    else
        assert(not target.source,"expected work selector")
        plan.entities[#plan.entities+1]=input
        plan.positions[input.name]=#plan.entities
        plan.bound[input.name]=Symbols.bound(target) and target or T.bind(target.name,spec)
    end
end

local function candidates(selector,context,item)
    if selector.items then
        local origin=context.anchor or context.origin or context.controller
        local source=context.source or origin
        local rule=context.refinement
        if rule then return refinement.candidates(rule,context,origin,source,item) end
        return filters.candidates(selector,origin,source,item)
    end
    local query=assert(selector.query,"expected a selector query or items function")
    local items=selector.anchor and a.invoke(query,context.anchor) or a.invoke(query)
    if item then return a.contains(items,item) end
    return items
end

local function recheck(self,read,controller,targets)
    local context={controller=controller,read=read}
    if self.origin then context.origin=read(self.origin) end
    if self.source then context.source=read(self.source) end
    return self:validate(read,context,targets or read("targets"))
end

local function available(plan,context)
    local checks={}
    plan:conversation(context,checks,true)
    local allowed=true
    for _,check in ipairs(checks) do allowed=a.and_then(allowed,check[2]) end
    return allowed
end

function T.define(spec)
    local context,bindings,preview=Context.compile(spec.context)
    local names=D.parameters(context)
    local plan=setmetatable({context=context,bindings=bindings,preview=preview,contextKeys=names,contextFields={},
        captures={},listSlot=#names+1,inputs={},known={},fixed={},events={},
        entities={},positions={},bound={},types={},refinements={},selectors=spec.selectors,configure=spec.configure,
        origin=spec.origin,source=spec.source,recheck=recheck,available=available,
        viewpoint=spec.viewpoint,groups=spec.groups,items=spec.items or candidates,
        membership=not spec.items and candidates or nil,accepts=spec.accepts,narrow=spec.narrow},{__index=Plan})
    for _,key in ipairs(names) do plan.known[key],plan.contextFields[key]=true,true end
    assert(not plan.origin or plan.known[plan.origin],"unknown target origin")
    assert(not plan.source or plan.known[plan.source],"unknown target source")
    for _,key in ipairs(sequence(spec.reserved or {},"reserved input names")) do plan.known[key]=true end
    plan.known.targets,plan.known.intent=true,true
    for _,capture in ipairs(sequence(spec.captures or {},"work captures")) do
        Context.capture(plan,capture)
    end
    plan.payment=spec.payment
    local products=spec.payment and spec.payment.inputs
    for _,payment in ipairs(sequence(products or {},"payment inputs")) do
        local input={name=payment.name,selector=payment.selector,kind=payment.kind,payment=true}
        register(plan,input,input.selector)
        plan.fixed[#plan.fixed+1]=input
    end
    plan.payments=#plan.fixed
    for i,target in ipairs(sequence(spec.targets or {},"targets")) do add(plan,target,i) end
    plan.dependencies=require("lua.standard.targets.dependencies")(plan.entities)
    local defer=spec.defer
    if defer==nil then defer=not (plan.payment and plan.payment.forTarget) end
    plan.direct=not plan.dependent and #plan.entities>0 and defer
    return plan
end

return require("lua.authoring.arguments").exports("S.Targets.",T)
