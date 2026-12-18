-- Keep resolution costs as plain declarations on the call. Repeated uses
-- of the same named terms share a definition and keep separate decisions.
local a=require("lua.author")
local sequence=require("lua.sequence")
local resolve=require("lua.standard.payment.costs.bindings").resolve
local quantity=require("lua.standard.payment.costs.declaration").quantity
local book=require("lua.standard.payment.offers.registration")
local M={}

local function terms(costs,key,types)
    local terms={}
    for i,cost in ipairs(sequence(costs,"resolution costs")) do
        assert(not cost.bind,"resolution payment cannot bind a declaration input")
        local rule=resolve(cost,types)
        local n=quantity(rule,cost.amount)
        key[#key+1]=cost.resource.."."..n
        terms[i]={resource=rule.name,declaration=rule,amount=n}
    end
    assert(#terms>0,"empty resolution costs")
    return terms
end

function M.Methods(options)
    local seen={}
    for _,method in ipairs(sequence(options,"payment methods")) do
        local id=method.id
        assert(type(id)=="string" and id:match("^[%w_]+$") and not seen[id],"invalid or duplicate method")
        seen[id]=true
        assert(method.costs,"expected method costs")
    end
    assert(#options>0,"empty payment methods")
    return {methods=options}
end

local function payment(types,name,source,payer,costs,optional)
    assert(optional==nil or type(optional)=="boolean","invalid optional payment flag")
    assert(type(name)=="string" and name:match("^[%w_]+$"),"invalid payment name")
    assert(source and payer,"expected payment source and payer")
    local key={optional and "MayPay" or "Pay",name}
    local payment={name=name,optional=optional}
    if costs.methods then
        M.Methods(costs.methods)
        payment.methods={}
        for i,method in ipairs(costs.methods) do
            key[#key+1]="method."..method.id
            payment.methods[i]={id=method.id,costs=terms(method.costs,key,types)}
        end
    else
        payment.costs=terms(costs,key,types)
    end
    local call=a.invoke(table.concat(key,"."),source,payer)
    call.payment=payment
    return call
end

function M.Paid(decision,method)
    local query=method and "PaidWith."..method or "Paid"
    return a.invoke(query,decision)
end

return function(types)
    local offers={Methods=M.Methods,Paid=M.Paid,compile=book.compile}
    function offers.Payment(name,source,payer,costs,optional)
        return payment(types,name,source,payer,costs,optional)
    end
    function offers.Pay(name,source,payer,costs)
        return a.discard(payment(types,name,source,payer,costs,false))
    end
    function offers.MayPay(name,source,payer,costs)
        return M.Paid(payment(types,name,source,payer,costs,true))
    end
    function offers.library(steps,entities,option)
        local graph=require("lua.standard.symbols").catalog()
        a.visit(steps,function(token)
            if token.payment then book.register(graph,token) end
        end)
        return book.compile(graph,entities,option)
    end
    return offers
end
