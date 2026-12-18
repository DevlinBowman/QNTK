-- Compile the same selector for discovery, single-subject checks, queued work
-- and live validation. Event inputs retain occurrence identity across copies.
local a=require("lua.author")
local pending=require("lua.standard.selection.pending")
local population=require("lua.standard.targets.pool")
local P={pool=population.pool,matches=population.matches,contextFor=population.contextFor}
P.selectionContext=require("lua.standard.targets.context").selection
P.install=require("lua.standard.targets.routes")

function P:conversation(context,checks,includeEvents)
    local slots={}
    local function current(controller,read)
        return {origin=context.origin,source=context.source,controller=controller or context.controller,
            read=read or context.read}
    end
    for _,input in ipairs(self.entities) do
        local function items(chosen,controller,read)
            return self:pool(input,current(controller,read),chosen,nil,includeEvents)
        end
        if checks and self.dependencies[input.name].root then
            -- Before the first prompt there is no bound prefix.
            local pool=items(function() return nil end)
            if self.payment and self.payment.forTarget then
                pool=a.filter(pool,"pricedTarget",self.payment.forTarget(a.var("pricedTarget")))
            end
            checks[#checks+1]={"pool."..input.name,a.lt(0,a.count(pool)),reason="insufficient targets"}
        end
        slots[#slots+1]={name=input.name,items=items}
    end
    if includeEvents then
        for _,event in ipairs(self.events) do
            local input=event.input
            if checks and not input.source then
                checks[#checks+1]={"pool."..input.name,a.lt(0,a.count(self:pool(input,context)))}
            end
            table.insert(slots,event.index,{
                name=input.name,kind="event",
                items=function(work,chosen,by,read) return self:pool(input,current(by,read),chosen,work) end,
                accepts=function(value,chosen,by,read) return self:matches(input,current(by,read),value,chosen) end,
            })
        end
    end
    return slots
end

function P:validate(read,context,targets)
    local valid=true
    local complete=a.eq(a.count(targets),#self.entities)
    for _,event in ipairs(self.events) do
        local value=read(event.name)
        valid=a.and_then(valid,self:matches(event.input,context,value,targets))
        complete=a.both(complete,a.negate(a.eq(value,a.opening())))
    end
    for i,input in ipairs(self.entities) do
        valid=a.and_then(valid,self:matches(input,context,a.nth(targets,i),targets))
    end
    return valid,complete
end

-- Different routes can forward the same context. Append only to a private
-- list so installing one route cannot change the next route's arity.
local function arguments(prefix)
    local values={}
    for i,value in ipairs(require("lua.sequence")(prefix,"context arguments")) do values[i]=value end
    return values
end

function P:arguments(params,prefix,fixed)
    local values=arguments(prefix)
    for _,input in ipairs(fixed and self.fixed or self.inputs) do
        local name=input.name
        params=params.." "..name..":"..(input.kind or "ref")
        local pos=self.positions[name]
        values[#values+1]=pos and a.nth(a.arg("targets"),pos) or a.arg(name)
    end
    return params,values
end

-- A waived payment is valid until a running effect actually needs the
-- missing subject. Reading a product must never substitute the payer.
function P:read(expression)
    if self.payment and self.payment.bindings[expression.name] then
        return require("lua.standard.payment.selection.products").requireProduct(expression)
    end
    return expression
end

-- The work and effect signatures use the same declared order. Private
-- bookkeeping stays on the work unless explicitly exposed to the effect.
function P:resolution(values)
    if not values then
        values={}
        for i,key in ipairs(self.contextKeys) do values[i]=a.arg(key) end
    end
    assert(#values==#self.contextKeys,"incorrect resolution context")
    local signature,args=self:arguments(self.context,values)
    local work=self:arguments(self.context.." targets:list",{},true)
    for _,field in ipairs(self.captures) do
        local suffix=" "..field.name..":"..field.type
        work=work..suffix
        if field.effect then
            signature=signature..suffix
            args[#args+1]=a.arg(field.name)
        end
    end
    return signature,args,work
end

function P:enqueue(prefix,selectEvents)
    local values=arguments(prefix)
    assert(#values+1==self.listSlot,"incorrect target context")
    values[#values+1]=a.empty()
    for _,input in ipairs(self.fixed) do
        values[#values+1]=selectEvents and input.kind=="event" and a.opening() or a.arg(input.name)
    end
    for _,field in ipairs(self.captures) do values[#values+1]=field.value end
    return values
end

function P:pack(context,selectEvents)
    assert(not (self.bindings and context),"work inputs already bound")
    local values=require("lua.inputs").pack(self.contextKeys,self.bindings or context or {},"work input")
    return self:enqueue(values,selectEvents)
end

-- Copies and triggers publish their own accepted arguments. A reset
-- or a rejected admission alone never grants selection authority.
function P:selections(work,proc,steps)
    steps=steps or {}
    for _,slot in ipairs(self.events) do
        local selector=self.types[slot.name]
        if selector.pending then
            steps[#steps+1]=pending.publish(selector,work,a.pending_at(work,proc,slot.name))
        end
    end
    return steps
end

function P:reset(work,proc)
    local steps={}
    if #self.entities+#self.events==0 then return steps end
    for _,field in ipairs(self.captures) do
        if field.onReselect then
            steps[#steps+1]=a.retarget_at(work,proc,field.name,field.value)
        end
    end
    if #self.entities>0 then steps[#steps+1]=a.retarget_at(work,proc,"targets",a.empty()) end
    for _,slot in ipairs(self.events) do
        steps[#steps+1]=a.retarget_at(work,proc,slot.name,a.opening())
    end
    return steps
end

function P:describe(row)
    row.labels,row.occurrences={},{}
    if self.payments>0 then
        row.products={}
        for i=1,self.payments do row.products[self.fixed[i].name]=self.listSlot+i end
    end
    if #self.entities>0 then row.targets=self.listSlot end
    for i,input in ipairs(self.entities) do row.labels[i]=input.name end
    for i,event in ipairs(self.events) do
        row.occurrences[i]={name=event.name,index=event.index,slot=event.slot}
    end
    return row
end

return P
