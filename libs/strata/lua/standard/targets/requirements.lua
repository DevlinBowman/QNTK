-- An admission rule that reads a selected input needs a concrete proposal.
-- Keep that decision in the route, including any permission reservations.
local a=require("lua.author")
local D=require("lua.standard.definition")
local decision=require("lua.standard.rulebook.decision")
local M={}

function M.link(scope,checks)
    local out={{"available",a.negate(a.waiting())}}
    for _,check in ipairs(decision.checks(checks or {})) do
        local copy={}
        for k,v in pairs(check) do copy[k]=v end
        local site="requires."..check[1]
        if check[2]~=nil then copy[2]=scope:lower(check[2],site) end
        if check.origin then copy.origin=scope:lower(check.origin,site..".origin") end
        out[#out+1]=copy
    end
    return out
end

local function needsInput(check,inputs)
    if check.permission then return true end
    local required=false
    a.visit({decision.condition(check,check[1])},function(token)
        if (token.op=="arg" or token.op=="original") and inputs[token.name] then required=true end
    end)
    return required
end

function M.split(plan,checks)
    local names,early,late={},{},{}
    for _,input in ipairs(plan.inputs) do names[input.name]=true end
    for _,check in ipairs(decision.checks(checks or {})) do
        -- Never evaluate a later requirement ahead of a missing argument.
        local stage=early
        if #late>0 or needsInput(check,names) then stage=late end
        stage[#stage+1]=check
    end
    return early,late
end

-- Most pools already express every applicable check. Replaying admission
-- per item is only necessary when a policy can change a complete proposal.
function M.project(query)
    local args={}
    for _,key in ipairs(D.parameters(query.params)) do args[#args+1]=a.arg(key) end
    local item=a.var("target.proposal")
    args[#args+1]=query.optionalInput and a.some_ref(item) or item
    local allowed=a.invoke(query.proposalFor..".allowed",unpack(args))
    local filtered=a.filter(a.var("items"),"target.proposal",allowed)
    local result=D.admit(query,{a.assign("items",filtered)})
    result.proposalFor=nil
    return result
end

-- A deferred route skips the full proposal. Once an intervention needs
-- that proposal, neither the host shortcut nor a raw command may bypass it.
function M.requireProposal(book,name)
    local reason="explicit inputs required"
    for i,def in ipairs(book.definitions) do
        if def.proposalFor==name then
            book.definitions[i]=M.project(def)
        elseif def.defers==name then
            local refuse=def.kind=="query" and decision.entry or a.guard
            local guarded=D.admit(def,{refuse(false,reason)})
            guarded.defers=nil
            book.definitions[i]=guarded
        end
    end
    for key,row in pairs(book.records.Targets or {}) do
        if row.route==name and row.direct then
            local copy={}
            for field,value in pairs(row) do copy[field]=value end
            copy.direct=false
            book.records.Targets[key]=copy
        end
    end
end

return M
