-- Bind a complete rulebook's admission and intervention policies to the
-- declared Actions. Isolated fragments and generated helpers remain private.
local signature=require("lua.inputs").signature
local D=require("lua.standard.definition")
local Symbol=require("lua.symbol")
local sequence=require("lua.sequence")
local decision=require("lua.standard.rulebook.decision")
local a=require("lua.author")

local function presence(def,owner,predicate,preview)
    local checks,types={},{}
    assert(predicate,"missing presence predicate for "..owner.id)
    for name,kind in signature(def.params) do types[name]=kind end
    local guard=preview and decision.entry or a.require_available
    for _,key in ipairs(sequence(owner.present,"present inputs")) do
        assert(types[key]=="ref","expected a distinct ref input "..owner.id.."."..key)
        types[key]=nil
        local condition=a.invoke(predicate,a.arg(key))
        checks[#checks+1]=guard(condition,"absent "..key,key)
    end
    return D.admit(def,checks)
end

local function publish(def,policy)
    local owner=Symbol.actionOf(def)
    if not owner then return def end
    assert(not def.boundPolicy,"already published "..owner.id)
    local preview=def.kind=="query"
    local step
    if not preview and policy.intervention then step=policy.intervention(owner) end
    if owner.present then def=presence(def,owner,policy.present,preview) end
    if step then def=D.intercept(def,step) end
    -- Both transformations return fresh definitions. Do not mark the
    -- reusable original, even when a second game installs another policy.
    if owner.present or step then def.boundPolicy=true end
    if not preview and owner.public then return D.asAction(def) end
    if def.pendingExport then return D.export(def) end
    return def
end

return function(book,policy)
    local result=D.compose(book)
    policy=policy or {}
    for key in pairs(policy) do
        assert(key=="present" or key=="intervention","unknown publication policy "..tostring(key))
    end
    for i,def in ipairs(result.definitions) do
        result.definitions[i]=publish(def,policy)
    end
    return result
end
