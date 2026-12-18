-- A Cost declares the instrument and supplier once. Each use produces a
-- quantity for the ordinary reservation, adjustment and receipt machinery.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard.symbols")
local M={}

function M.quantity(cost,n,implicit)
    if n==nil and cost.instrument~="resource" then n=1 end
    local minimum=implicit and 0 or 1
    assert(type(n)=="number" and n%1==0 and n>=minimum and n<=2147483647,"invalid cost amount")
    assert(cost.instrument~="operation" or n<=1,"operation cost requires one use")
    return n
end

local function amount(self,n)
    return {declaration=self,resource=self.name,amount=n}
end

local function selectItem(self,name,n)
    local term=amount(self,n)
    term.bind=name
    if name then
        term.product=S.binding(name,self.product)
        if self.as then term[self.as]=term.product end
    end
    return term
end

-- The same quantity rule can produce an expression for admission or
-- read a detached value for a trusted host inspecting that declaration.
function M.base(cost,term,context,session)
    assert(term.resource==cost.name and (not term.declaration or term.declaration==cost),"wrong cost type")
    if term.application then
        local expected=cost
        if session then expected=cost.id end
        assert(term.application.definition==expected,"foreign cost "..cost.name)
    end
    if term.baseQuery then
        assert(cost.instrument=="resource" and not term.targetField,"invalid quoted resource")
        local amount=M.quantity(cost,term.amount,false)
        if session then return session:query(context.actor,term.baseQuery,{context.payer,amount}) end
        return a.invoke(term.baseQuery,context.payer,amount)
    elseif term.targetField then
        assert(cost.instrument=="resource" and not term.amount,"invalid target-priced resource")
        if session then return context.target and session:get(context.target,term.targetField) or 0 end
        return a.get(assert(context.target,"payment requires a target"),term.targetField)
    end
    return M.quantity(cost,term.amount,context.implicit)
end

local function build(cost,term,context,spec,payment)
    local n=M.base(cost,term,context)
    local supplier=context.origin
    if spec.supplier then supplier=assert(spec.supplier(context),"missing cost supplier") end
    local instrument={
        application=term.application,key=cost.name,subject=supplier,operation=cost.operation,amount=n,
        adjust=context.quote,returnsDebit=spec.returnsDebit,reason=spec.reason or "insufficient "..cost.name,
    }
    if spec.candidates then
        instrument.candidates=spec.candidates(context,supplier)
        instrument.bind, instrument.selector=term.bind,cost.name
        if term.bind then
            assert(cost.product,"cost has no product type")
            instrument.key="input."..term.bind
            instrument.reason=spec.invalid or "invalid "..cost.name
        end
        return payment.Selection(instrument)
    end
    assert(not term.bind,"expected a selection cost")
    if spec.ready then
        instrument.key=spec.key or cost.name
        instrument.ready=spec.ready(supplier,context)
        return payment.Operation(instrument)
    end
    local balance=cost.balance
    instrument.balance=S.is(balance,"Field") and a.get(supplier,balance) or balance(supplier)
    instrument.boundary=spec.boundary
    instrument.minimum=context.quote and 0 or 1
    return payment.Resource(instrument)
end

-- Plain numeric fields get a guarded subtraction. A game can designate
-- another operation or supply a transaction over a selected subject.
local function operation(label,spec,instrument)
    if spec.operation then
        assert(not spec.debit,"duplicate cost operation")
        return spec.operation
    end
    local function build(self)
        local supplier=a.arg("supplier")
        local params="supplier:ref"
        local value
        if instrument=="resource" then
            params,value=params.." amount:int",a.arg("amount")
        elseif instrument=="selection" then
            params,value=params.." item:ref",a.arg("item")
        end
        if spec.debit then
            local body=spec.debit(supplier,value)
            if spec.fulfilled then
                body={unpack(body)}
                body[#body+1]=a.guard(spec.fulfilled(supplier,value),"unfulfilled "..label)
            end
            return D.scope(D.procedure(self,params,body),"action")
        end
        local balance=a.get(supplier,spec.balance)
        return D.procedure(self,params,{
            a.guard(a.between(value,1,balance),"insufficient "..label),
            a.set(supplier,spec.balance,a.sub(balance,value)),
        })
    end
    assert(spec.debit or S.is(spec.balance,"Field"),"cost requires a payment operation")
    assert(not spec.returnsDebit,"debit evidence requires a declared operation")
    return S.executable("Operation","Pay"..label,{build=build})
end

local properties={name=true,policy=true,resource=true,balance=true,boundary=true,
    operation=true,debit=true,returnsDebit=true,fulfilled=true,supplier=true,
    ready=true,key=true,candidates=true,product=true,as=true,reason=true,invalid=true}

function M.define(payment,label,spec)
    for key in pairs(spec) do assert(properties[key],"unknown cost property "..tostring(key)) end
    spec=require("lua.standard.payment.costs.account").named(spec)
    local instrument
    for key,kind in pairs({balance="resource",candidates="selection",ready="operation"}) do
        if spec[key] then
            assert(not instrument,"ambiguous cost instrument")
            instrument=kind
        end
    end
    assert(instrument,"missing cost instrument")
    assert(not spec.fulfilled or spec.debit,"fulfillment check requires a debit")
    if spec.balance then
        assert(S.is(spec.balance,"Field") and spec.balance.type=="int" or S.is(spec.balance,"Query"),"expected a balance field or query")
    end
    if spec.as~=nil then
        local reserved={resource=true,amount=true,declaration=true,bind=true,product=true}
        assert(spec.product and type(spec.as)=="string" and spec.as:match("^[%a_][%w_]*$")
            and not reserved[spec.as],"invalid payment product alias")
    end
    local contract={literals={amount="integer"},expressions={amount=true},
        label=label,instrument=instrument,balance=spec.balance,product=spec.product,as=spec.as,
        operation=operation(label,spec,instrument),
        call=spec.product and selectItem or amount,
        build=function(self,term,ctx) return build(self,term,ctx,spec,payment) end}
    assert(S.is(contract.operation,"Operation"),"expected a payment operation")
    assert(not spec.product or instrument=="selection","expected a selection cost")
    for key,value in pairs(spec.policy or {}) do
        assert(not properties[key] and contract[key]==nil,"reserved cost property")
        contract[key]=value
    end
    return S.executable("Cost",spec.name or label:lower(),contract)
end
return M
