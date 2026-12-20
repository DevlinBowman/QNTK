-- Give named builder outputs and setup restrictions a public description.
-- Executable use is still proven by the existing application field checker.
local P = require("lua.standard.authoring.parameter")
local snapshot = require("lua.symbol").snapshot
local ordered = require("lua.standard.symbols.order")
local Contract = {}
local roles = {setup=true,requirement=true,contribution=true,result=true}

function Contract.inputs(checks)
    local inputs = {}
    for key,check in pairs(checks) do
        local info = P.describe(check)
        info.role = info.role or (info.literal and "argument" or "declaration")
        inputs[key] = info
    end
    return inputs
end

local function merge(original,added,validate)
    local result = snapshot(original or {})
    for key,value in pairs(added or {}) do
        assert(type(key)=="string" and key~="" and result[key]==nil,"invalid or repeated contract field "..tostring(key))
        assert(validate(value),"invalid contract for "..key)
        result[key] = value
    end
    return result
end

function Contract.extend(parent,spec)
    if not spec then return parent end
    for key in pairs(spec) do
        assert(key=="outputs" or key=="requires","unknown contract field "..tostring(key))
    end
    if spec.outputs then assert(next(spec.outputs),"expected named output roles") end
    local outputs = merge(parent and parent.outputs,spec.outputs,function(role) return roles[role] end)
    local checks = merge(parent and parent.checks,spec.requires,function(fn) return type(fn)=="function" end)
    return {outputs=outputs,checks=checks,requires=ordered(checks)}
end

function Contract.describe(checks,spec)
    if not spec then
        for _,check in pairs(checks) do
            if P.describe(check).role then return {inputs=Contract.inputs(checks)} end
        end
        return
    end
    return {inputs=Contract.inputs(checks),outputs=spec.outputs,requires=spec.requires}
end

function Contract.validate(spec,use,name)
    if not spec then return end
    for _,key in ipairs(spec.requires) do
        assert(spec.checks[key](snapshot(use))==true,name.." failed setup requirement "..key)
    end
end

function Contract.outputs(spec,part)
    if not spec or not next(spec.outputs) then return part end
    assert(type(part)=="table","expected named builder outputs")
    for key in pairs(part) do assert(spec.outputs[key],"undeclared output "..tostring(key)) end
    for key,role in pairs(spec.outputs) do
        local value = part[key]
        assert(value~=nil,"missing output "..key)
        if role=="setup" then
            assert(type(value)=="number" or type(value)=="boolean" or type(value)=="string",
                "expected a setup scalar for "..key)
        elseif role=="requirement" then
            assert(type(value)=="table" and value.op=="require","expected a guard for "..key)
        else
            assert(type(value)=="table" and value.op,"expected an instruction for "..key)
        end
    end
    return part
end

function Contract.validateValues(checks, values, path)
    assert(type(values) == "table", path .. " expected a table")
    for key in pairs(values) do
        assert(checks[key], path .. " unknown parameter " .. tostring(key))
    end

    local result = {}
    for key, check in pairs(checks) do
        result[key] = check(values[key], path .. "." .. key)
    end
    return result
end

return Contract
