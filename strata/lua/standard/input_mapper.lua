-- Link declared properties to the actual argument positions of installed
-- Actions. A mapper rewrites only the selected inputs of one authored call.
local Symbol=require("lua.symbol")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")

local function signatures(book)
    local index={}
    for _,def in ipairs(book.definitions) do
        local action=Symbol.primary(def,"Action")
        if action then index[action]=def end
    end
    return index
end

local function planFor(def)
    local names,slots=D.parameters(def.params),{}
    for i,key in ipairs(names) do slots[key]=i end
    return {action=def.declaration,fields={},slots=slots,count=#names}
end

local function bind(index,plans,action,field)
    assert(Symbol.is(action,"Action"),"expected an Action")
    local definition=assert(index[action],"unregistered "..action.id)
    local plan=plans[action.name] or planFor(definition)
    assert(plan.action==action,"ambiguous Action "..action.name)
    local key=assert(field.input,"missing input on "..field.id)
    local slot=assert(plan.slots[key],"missing "..key.." input on "..action.name)
    assert(not plan.fields[slot],"duplicate mapping for "..action.name.."."..key)
    plan.fields[slot]=field
    plans[action.name]=plan
end

local function map(call,plan,transform)
    assert(type(call.name)=="string" or call.name==plan.action,"foreign Action "..plan.action.name)
    assert(#call.inputs==plan.count,"invalid arguments for "..plan.action.name)
    local result={}
    for k,v in pairs(call) do result[k]=v end
    result.inputs={}
    for i=1,plan.count do
        local field,base=plan.fields[i],call.inputs[i]
        if field then
            assert(base~=nil,"missing input "..field.input)
            base=transform(field,base,plan.action)
            assert(base~=nil,"missing result for "..field.id)
        end
        result.inputs[i]=base
    end
    return result
end

return function(book,properties,transform)
    assert(type(transform)=="function","expected an input transform")
    local index,plans=signatures(book),{}
    for _,field in pairs(properties) do
        assert(Symbol.is(field),"expected a property declaration")
        for _,action in ipairs(sequence(field.actions or {},"property actions")) do bind(index,plans,action,field) end
    end
    return function(call)
        assert(call.op=="call","expected an authored call")
        local plan=plans[Symbol.name(call.name)]
        if plan then return map(call,plan,transform) end
        return call
    end
end
