-- Generate guards and bounded existence questions over a synchronous
-- action. Selection and rollback stay in the native expression evaluator.
local domain=require("lua.standard.targets.domain")
local checked=require("lua.standard.targets.cycles")
local D=require("lua.standard.definition")
local a=require("lua.author")
local unpackValues=table.unpack or rawget(_G,"unpack")
local M={}

local function admitted(action,values)
    return not action.admission or domain.read(action.admission,action.gate,values)
end

-- Discovery can filter an entire pool. A direct command only checks
-- its submitted member. Each trial checks its member inside the rollback.
local function filter(slot,values)
    local pool=domain.read(slot.query,slot.keys,values)
    local candidate="candidate."..slot.name
    values[slot.index]=a.var(candidate)
    local test=domain.read(slot.accepts,slot.dependencies,values)
    values[slot.index]=a.arg(slot.name)
    return D.query(slot.filtered,slot.filtered.params,"list",a.filter(pool,candidate,test))
end

local function outcomeGate(action,result)
    for _,gate in ipairs(result.gates or {}) do
        if gate.action==action then return gate.query end
    end
    return result
end

function M.execute(action,spec)
    for k in pairs(spec) do
        assert(k=="apply" or k=="outcome" or k=="snapshot" or k=="commit",action.id.." unexpected execution field "..k)
    end
    local checks,values,guards,definitions={},{},{},{}
    local valid=true
    for i,slot in ipairs(action.domain) do
        local value=a.arg(slot.name)
        local belongs=domain.accepts(slot,values,value)
        valid=a.and_then(valid,belongs)
        checks[i]=a.guard(belongs,slot.reason or "invalid "..slot.name,slot.name)
        values[i]=value
        if slot.accepts then
            definitions[#definitions+1]=filter(slot,values)
            local test=domain.read(slot.accepts,slot.dependencies,values)
            valid=a.and_then(valid,test)
            guards[#guards+1]=a.guard(test,slot.reason or "invalid "..slot.name,slot.name)
        end
    end
    if action.admission then checks[#checks+1]=a.guard(admitted(action,values),"not admitted") end
    if spec.outcome then
        local gate=outcomeGate(action,spec.outcome)
        checks[#checks+1]=a.guard(a.eq(gate(),0),"game over")
    end
    for _,step in ipairs(require("lua.sequence")(spec.snapshot or {},"snapshots")) do
        assert(step.op=="let",action.id.." expected a snapshot binding")
    end
    local allowed=a.and_then(valid,admitted(action,values))
    if spec.outcome then allowed=a.and_then(allowed,a.eq(spec.outcome(),0)) end
    definitions[#definitions+1]=checked(D.query(action.admitted,action.params,"bool",allowed))
    if action.completion then
        definitions[#definitions+1]=checked(D.query(action.completion,"","bool",M.possible(action,"execution")))
    end
    local operation=D.procedure(action.operation,action.params,D.steps(guards,(assert(spec.apply,"missing action body"))))
    local command=D.command(action,action.params,D.steps(checks,spec.snapshot or {},
        D.invoker(operation)(unpackValues(values)),spec.commit or {}))
    definitions[#definitions+1]=checked(operation)
    definitions[#definitions+1]=command
    return {definitions=definitions}
end

-- Logical or with short circuiting. An unvisited branch can contain an
-- expensive trial, a refusal or an error and must remain unobserved.
local function either(first,second)
    return a.negate(a.and_then(a.negate(first),a.negate(second)))
end

local function alternatives(slot,values,visit)
    local test=false
    for i=#slot.values,1,-1 do test=either(visit(slot.values[i]),test) end
    if not slot.when then return test end
    local active=domain.read(slot.when,slot.keys,values)
    return either(a.and_then(active,test),a.and_then(a.negate(active),visit(slot.otherwise)))
end

local function validate(action,slots,fixed)
    local known={}
    for _,slot in ipairs(slots) do known[slot.name]=slot.kind end
    for key,value in pairs(fixed) do
        local path=action.id.."."..tostring(key)
        local kind=assert(known[key],path.." unknown binding")
        local expr=type(value)=="table" and value.op
        local integer=type(value)=="number" and value%1==0
        assert(expr or (kind=="int" and integer),path.." expected "..kind.." binding")
        assert(expr~="ref" or kind=="ref",path.." expected int binding")
    end
end

function M.possible(action,question,fixed)
    assert(question=="admission" or question=="execution",action.id.." expected admission or execution")
    local slots,values=assert(action.domain,"missing finite domains"),{}
    if fixed==nil then fixed={} end
    assert(type(fixed)=="table",action.id.." expected named bindings")
    validate(action,slots,fixed)
    local function search(i)
        local slot=slots[i]
        if not slot then
            if question=="admission" then return action.admitted(unpackValues(values)) end
            return a.permits(action.operation,unpackValues(values))
        end
        local function visit(value)
            values[i]=value
            local result=search(i+1)
            values[i]=nil
            return result
        end
        local value=fixed[slot.name]
        if value~=nil then return a.and_then(domain.accepts(slot,values,value),visit(value)) end
        if not slot.query then return alternatives(slot,values,visit) end
        local key=action.name..".choice."..i
        return a.any(domain.read(slot.query,slot.keys,values),key,visit(a.var(key)))
    end
    return search(1)
end

return M
