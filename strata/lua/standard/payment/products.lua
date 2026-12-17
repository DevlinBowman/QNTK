-- A named selection supplies one optional reference. Retain the first paid
-- subject through later choices and only require its presence when a reader runs.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Symbol=require("lua.symbol")
local M={}

function M.present(value)
    return a.negate(a.eq(value,a.no_ref()))
end

function M.requireProduct(value)
    return a.invoke("Payment.product",value)
end

function M.definition()
    local value=a.arg("value")
    return D.export(D.procedure("Payment.product","value:optional_ref",{
        a.require_available(M.present(value),"payment supplied no subject"),
    },"ref",a.nth(a.ref_items(value),1)))
end

-- A waived input must be absent, even if its former candidate is still legal.
-- The adjusted quantity can also grow, leaving further selections to reservation.
function M.selection(spec,priced)
    local name=spec.bind
    assert(type(name)=="string" and name:match("^[%a_][%w_]*$"),"expected a payment binding name")
    assert(not (spec.selected or spec.waived or spec.parameter),"bind owns the payment input")
    local value=a.arg(name)
    local items=a.ref_items(value)
    local function allows(n)
        local count=a.eq(a.count(items),a.min(1,n))
        local remaining=a.max(0,a.sub(n,1))
        local included=require("lua.standard.collections").subset(items,spec.candidates)
        local possible=a.selection_options(items,{{items=spec.candidates,count=remaining}},true)
        return a.both(count,a.both(included,possible))
    end
    local term=priced("selection",spec,spec.amount or 1,allows)
    term.check.parameter=name
    term.product={name=name,selector=spec.selector or Symbol.name(spec.operation,"Operation"),kind="optional_ref"}
    term.preselected=items
    term.present=M.present(value)
    term.value=M.requireProduct(value)
    return term
end

function M.first(term,amount)
    if term.preselected then return term.preselected end
    if term.selected then return a.take(a.list(term.selected),a.min(1,amount)) end
    return a.empty()
end

-- Keep the actual check assigned by the reservation plan. Two products
-- can use the same operation, and a separate rule can report the same parameter.
function M.register(plan,term,check)
    local input=term.product
    assert(not plan.bindings[input.name],"duplicate payment binding "..input.name)
    plan.inputs[#plan.inputs+1]=input
    plan.bindings[input.name]={amount=term.amount,candidates=term.candidates,check=check}
end

-- A parameter on a refusal is diagnostic. Only the check owned by that
-- particular selection belongs at its prompt. Check joint reservations last.
function M.stage(plan,choices)
    plan.inputs,plan.bindings=choices.inputs,choices.bindings
    plan.beforeInputs,plan.afterInputs={},{}
    for _,check in ipairs(plan.requires) do
        local bound=choices.bindings[check.parameter]
        if not bound or bound.check~=check then
            local joint=check.afterInputs and #plan.inputs>0
            local stage=joint and plan.afterInputs or plan.beforeInputs
            stage[#stage+1]=check
        end
    end
end

-- Inspect the original enqueue, including after settlement. Retargeting and
-- copy edits cannot rewrite the evidence of the original commitment.
function M.inspect(session,work,contract)
    local entry=session:entry(session:position(work))
    assert(entry.kind=="enqueue" or entry.kind=="copy","expected pending or historical work")
    if type(contract)=="string" then contract=session:record(contract,entry.name)
    else assert(contract and contract.proc==entry.name,"payment contract does not match work") end
    local products={}
    for name,slot in pairs(contract.products or {}) do
        local value=assert(entry.args[slot],"missing payment input")
        products[name]={present=value~=0,subject=value~=0 and value or nil}
    end
    return products
end

return M
