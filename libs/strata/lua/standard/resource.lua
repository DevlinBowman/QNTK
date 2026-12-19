-- A spendable quantity protects its floor and uses the ordinary adjustment
-- for payment. A partial or redirected debit cannot satisfy an exact cost.
local sequence=require("lua.sequence")
local a=require("lua.author")
local D=require("lua.standard.definition")
local Q=require("lua.standard.state.quantity")
local S=require("lua.symbol")
local R={}

local function debit(q,spec,key,label)
    local subject,n=a.arg(key),a.arg("amount")
    local applied=a.var("resource.applied")
    local reason=spec.reason or "insufficient "..label
    local body={
        a.guard(a.eq(subject,a.original(key)),"changed supplier"),
        a.guard(a.eq(n,a.original("amount")),"changed cost"),
        a.guard(a.between(n,1,q.available(subject)),reason),
        a.let("resource.applied",q.change(subject,a.sub(0,n))),
        a.guard(a.eq(applied,a.sub(0,n)),"unfulfilled "..label),
    }
    if spec.paid then
        for _,step in ipairs(sequence(spec.paid(subject,n),"payment steps")) do body[#body+1]=step end
    end
    return D.scope(D.procedure(q.operation,key..":ref amount:int",body),"action")
end

function R.define(name,spec)
    spec=spec or {}
    local q=Q.define(name,spec)
    local key=spec.subject or "subject"
    local floor=q.records.Quantity[name].minimum
    q.available=S.define("Query",name..".available",{params=key..":ref",returns="int",balanceField=q.field})
    q.operation=S.define("Operation",spec.debit or name..".spend")
    q.records.Resource={[name]={quantity=name,available=q.available.name,operation=q.operation.name}}
    q.definitions[#q.definitions+1]=D.query(q.available,key..":ref","int",a.sub(q.value(a.arg(key)),floor))
    q.definitions[#q.definitions+1]=debit(q,spec,key,name)
    function q.spend(item,n) return a.invoke(q.operation,item,n) end
    return q
end
return require("lua.authoring.arguments").exports("S.Resource.",R)
