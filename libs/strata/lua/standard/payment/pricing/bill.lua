-- Build bills in a declared settlement order. An adjustment can introduce
-- an absent cost at base zero without bypassing eligibility or affordability.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard.symbols")
local sequence=require("lua.sequence")
local B={}

local function context(ctx)
    local payer=ctx.payer or a.actor()
    return {origin=ctx.origin or payer,source=ctx.source or ctx.origin or payer,
        payer=payer,category=ctx.category,target=ctx.target}
end

local function term(book,cost,item,ctx,added)
    local quote
    if ctx.category~=nil and book.spec.layers then
        local layer=assert(book.spec.layers[cost.name],"missing price for "..cost.name)
        quote=function(base) return layer.quote(ctx.origin,base,ctx.category) end
    elseif book.spec.adjust then quote=book.spec.adjust(cost,ctx) end
    assert(not added or quote,"added costs need a price")
    return cost:build(item or {resource=cost.name,amount=0},{
        origin=ctx.origin,source=ctx.source,payer=ctx.payer,target=ctx.target,implicit=added,quote=quote,
    })
end

-- Compile each zero-base check once, regardless of the number of commands.
-- Only active additions participate in affordability, reservation and debit.
local function checks(book,cost,defs)
    local params="origin:ref source:ref payer:ref category:int"
    local ctx={origin=a.arg("origin"),source=a.arg("source"),payer=a.arg("payer"),category=a.arg("category")}
    local added=term(book,cost,nil,ctx,true)
    local active=book.spec.active(cost)
    local name=book.name.."."..cost.name
    defs[#defs+1]=D.guarded_query(name..".amount",params,"int",active,added.amount,0)
    defs[#defs+1]=D.guarded_query(name..".available",params,"bool",active,added.check[2],true)
    if book.spec.eligible then
        local allowed=a.either(a.eq(added.amount,0),book.spec.eligible(cost,ctx))
        defs[#defs+1]=D.guarded_query(name..".eligible",params,"bool",active,allowed,true)
    end
end

function B:quotes(spec)
    assert(self.spec.layers,"expected inspectable price layers")
    return require("lua.standard.payment.pricing.quotes")(self,spec)
end

function B:library()
    local defs={}
    if self.spec.active then
        for _,cost in ipairs(self.costs) do checks(self,cost,defs) end
    end
    return D.compose(self.payment.library(self.costs),{definitions=defs})
end

local function additional(book,cost,ctx,authority)
    local added=term(book,cost,nil,ctx,true)
    local function test(suffix)
        return a.invoke(book.name.."."..cost.name..suffix,ctx.origin,ctx.source,ctx.payer,ctx.category)
    end
    added.active=book.spec.active(cost)
    added.amount=test(".amount")
    if added.claim then added.claim.amount=added.amount end
    added.check[2]=test(".available")
    if book.spec.eligible then
        authority[#authority+1]={"authority."..cost.name,test(".eligible"),
            reason="ineligible "..cost.name.." payment source"}
    end
    return added
end

local function option(self,costs,ctx)
    local order,items={},{}
    for _,item in ipairs(sequence(costs,"costs")) do
        local key=item.resource
        assert(self.byName[key],"unknown cost "..tostring(key))
        assert(not items[key],"duplicate cost "..key)
        items[key]=item
    end
    local authority={}
    if #costs>0 and self.spec.authority then
        for i,check in ipairs(sequence(self.spec.authority(costs,ctx),"payment authority")) do authority[i]=check end
    end
    for _,cost in ipairs(self.costs) do
        local item=items[cost.name]
        if item then order[#order+1]=term(self,cost,item,ctx,false)
        elseif self.spec.active and ctx.category~=nil then
            order[#order+1]=additional(self,cost,ctx,authority)
        end
    end
    return {terms=order,authority=authority}
end

function B:option(costs,ctx)
    return option(self,costs,context(ctx or {}))
end

local function plan(self,costs,ctx)
    local bill=option(self,costs or {},ctx)
    if #bill.terms==0 then return nil end
    bill.payer,bill.source=ctx.payer,ctx.source
    bill.skipEmpty=not costs or #costs==0
    local plan=self.payment.All(bill)
    if bill.skipEmpty then
        local active=false
        for _,cost in ipairs(self.costs) do active=a.either(active,self.spec.active(cost)) end
        local capture=plan.capture
        plan.capture=function(key,cause) return {a.when(active,capture(key,cause))} end
        plan.apply=plan.capture()
    end
    return plan
end

function B:plan(costs,ctx)
    local supplied=context(ctx or {})
    if supplied.target then return plan(self,costs,supplied) end
    return require("lua.standard.payment.costs.bindings").forDeclaration(costs,function(target)
        local inputs=context(supplied)
        inputs.target=target
        return plan(self,costs,inputs)
    end)
end

return function(payment,name,spec)
    local terms={costs=true,layers=true,adjust=true,authority=true,eligible=true,active=true}
    for key in pairs(spec) do assert(terms[key],"unknown pricing term "..key) end
    local costs=sequence(spec.costs,"ordered costs")
    assert(#costs>0 and (spec.layers or type(spec.adjust)=="function"),"expected costs and adjustment policy")
    assert(not spec.eligible or spec.active,"eligibility requires an added cost policy")
    local names={}
    for _,cost in ipairs(costs) do
        assert(S.is(cost,"Cost") and not names[cost.name],"invalid or duplicate pricing cost")
        names[cost.name]=cost
    end
    return setmetatable({payment=payment,name=name,spec=spec,costs=costs,byName=names},{__index=B})
end
