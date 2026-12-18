-- Resolve nominal costs once at the authoring boundary. A product belongs
-- to its declaration scope even when several commands share a cost type.
local a=require("lua.author")
local S=require("lua.standard.symbols")
local sequence=require("lua.sequence")
local products=require("lua.standard.payment.selection.products")
local compilePlan=require("lua.standard.payment.settlement.plan")
local M={}
local fields={resource=true,declaration=true,amount=true,product=true,bind=true}

function M.resolve(term,types)
    local declared=term.declaration
    local cost=declared
    if types then cost=types[term.resource] end
    assert(S.is(cost,"Cost") and cost.name==term.resource,"unknown cost "..tostring(term.resource))
    assert(not declared or declared==cost,"foreign cost "..cost.name)
    for key in pairs(term) do
        assert(fields[key] or key==cost.as,"unknown cost field "..tostring(key))
    end
    return cost
end

local function product(scope,cost,item,reader)
    local binding=item.product
    if not binding then
        assert(not item.bind,"missing cost binding")
        return
    end
    assert(not cost.as or item[cost.as]==binding,"conflicting cost bindings")
    assert(S.bound(binding) and cost.product==binding.result and item.bind==binding.name,
        "invalid product for "..cost.name)
    scope:bind(binding,reader)
end

-- A generated payment helper represents exactly one declaration. Added
-- charges and unlinked instruments do not designate a printed application.
function M.owner(terms)
    local owner
    for _,term in ipairs(terms) do
        local app=term.application
        if app then
            assert(S.is(app.owner) and (not owner or owner==app.owner),"conflicting payment owners")
            owner=app.owner
        end
    end
    return owner
end

function M.link(scope,terms,types,reader,method)
    local linked={}
    for i,item in ipairs(sequence(terms,"costs")) do
        local cost=M.resolve(item,types)
        local site=(method and "methods."..method.."." or "").."costs."..i
        local price=S.is(item.amount,"Field")
        local amount
        if price then
            assert(cost.instrument=="resource" and item.amount.type=="int","expected integer target price")
            amount={op="get"}
        else
            amount=require("lua.standard.payment.costs.declaration").quantity(cost,item.amount)
        end
        local bind=scope:application(site,cost,{role="cost",values={amount=amount}})
        local term={resource=cost.name,application={owner=scope.owner,site=site,definition=cost},bind=item.bind}
        if item.bind then bind("bindings."..item.bind,"product") end
        product(scope,cost,item,reader)
        if price then
            bind(site..".quantity","quantity")
            term.targetField=scope.graph:use(scope.owner,site..".quantity",item.amount)
        else
            term.amount=amount
        end
        linked[i]=term
    end
    return linked
end

-- A field-priced bill needs a concrete selection before commitment. Generate
-- both the eligibility predicate and the debit from the same complete quote.
function M.forDeclaration(terms,quote)
    for _,term in ipairs(terms or {}) do
        if term.targetField then
            local plan=quote(a.nth(a.arg("intent"),1))
            plan.forTarget=function(item)
                local valid=true
                for _,check in ipairs(quote(item).requires) do
                    valid=a.and_then(valid,check[2])
                end
                return valid
            end
            return plan
        end
    end
    return quote()
end

-- Standalone commands use the actor as payer and source. Rulebooks with a
-- different supplier or admission order can use link and their own plan.
function M.command(scope,costs)
    local graph=scope.graph
    local linked=M.link(scope,costs,nil,products.requireProduct)
    if #linked==0 then return end
    local actor=a.actor()
    graph.costs=graph.costs or {}
    for _,term in ipairs(costs) do graph.costs[term.resource]=term.declaration end
    return M.forDeclaration(linked,function(target)
        local context={origin=actor,source=actor,payer=actor,target=target}
        local terms={}
        for i,item in ipairs(linked) do terms[i]=costs[i].declaration:build(item,context) end
        return compilePlan{payer=actor,source=actor,terms=terms}
    end)
end

return M
