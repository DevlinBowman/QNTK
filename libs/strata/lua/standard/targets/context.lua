-- Bind typed work inputs to their declaration expressions once. The plan
-- supplies the same ordered context to selectors, admission and resolution.
local a=require("lua.author")
local inputs=require("lua.inputs")
local sequence=require("lua.sequence")
local M={}

local function validate(field,label)
    local name=field.name
    assert(type(name)=="string" and name:match("^[%a_][%w_.]*$"),"invalid "..label.." name")
    assert(type(field.type)=="string" and field.type:match("^[%w_]+$"),"invalid "..label.." type "..name)
    assert(field.value~=nil,"missing "..label.." "..name)
    return name
end

function M.compile(fields)
    if type(fields)~="table" then return fields or "" end
    local params,values,preview={},{},{}
    for i,field in ipairs(sequence(fields,"work inputs")) do
        local name=validate(field,"work input")
        assert(name~="targets" and name~="intent" and values[name]==nil,"duplicate work input "..name)
        params[i]=name..":"..field.type
        values[name]=field.value
        preview[name]=field.preview
        if field.preview==nil then preview[name]=field.value end
    end
    return table.concat(params," "),values,preview
end

function M.capture(plan,field)
    local name=validate(field,"capture")
    assert(not plan.known[name],"duplicate work capture "..name)
    assert(field.effect==nil or type(field.effect)=="boolean","invalid capture visibility")
    assert(field.onReselect==nil or type(field.onReselect)=="boolean","invalid capture renewal")
    plan.captures[#plan.captures+1]=field
    plan.known[name]=true
end

-- The command and its work can share a name (e.g. an ID recovered to a
-- reference). A selectable input cannot shadow a command argument.
function M.checkParameters(plan,params)
    local names={intent=true,targets=true}
    for name in inputs.signature(params) do
        assert(not names[name],"duplicate command parameter "..name)
        names[name]=true
    end
    for _,input in ipairs(plan.inputs) do
        assert(not names[input.name],"duplicate input "..input.name)
    end
end

function M.selection(plan,controller,values)
    values=values or plan.preview or {}
    local function read(key)
        assert(values[key]~=nil,"missing target context "..key)
        return values[key]
    end
    return {origin=values[plan.origin],source=values[plan.source],controller=controller,read=read}
end

-- Admission checks may read arguments that no committed step needs. Walk
-- nested expressions once at compile time and preserve the command order.
function M.forward(spec,steps)
    if spec.forward or spec.values then return spec.forward or "",spec.values or {} end
    if not spec.params then return "",{} end
    local used,params,values={},{},{}
    a.visit(steps,function(token)
        if token.op=="arg" or token.op=="original" then used[token.name]=true end
    end)
    for key,kind in inputs.signature(spec.params) do
        if used[key] then
            params[#params+1]=key..":"..kind
            values[#values+1]=a.arg(key)
        end
    end
    return table.concat(params," "),values,preview
end

return M
