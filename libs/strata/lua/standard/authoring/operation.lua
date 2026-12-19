-- Derive one callable proposal and its ordered applications from the same
-- checked action family. The catalog still owns attribution and lowering.
local P=require("lua.standard.authoring.parameter")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local transaction=require("lua.standard.symbols.transaction")
local composition=require("lua.standard.symbols.composition")
local boundary=require("lua.authoring.arguments")
local a=require("lua.author")
local unpackValues=table.unpack or rawget(_G,"unpack")

local function proposal(symbol,input,implement)
    local spec=implement(input.byName)
    for key in pairs(spec) do
        assert(key=="apply" or key=="result" or key=="value" or key=="requires" or key=="public",
            symbol.id.." unsupported implementation field "..tostring(key))
    end
    local checks={unpackValues(input.requires)}
    for _,check in ipairs(require("lua.sequence")(spec.requires or {},"requirements")) do
        checks[#checks+1]=check
    end
    return R.action(symbol,{params=input.params,original=input.original,requires=checks,apply=spec.apply,
        public=spec.public,result=spec.result,value=spec.value})
end

local function parent(scope,name,role,uses,consume)
    local body,results={},{}
    for i,call in ipairs(uses) do
        if consume then
            local key=role.."."..i
            body[i],results[i]=a.let(key,call),a.var(key)
        else
            body[i]=call
        end
    end
    if consume then body=D.steps(body,consume(results)) end
    local command=D.command(name,"",body)
    command.declaration=scope.owner
    return command
end

return function(tool,checks,verified,implement)
    local symbol=tool.symbol
    for key,check in pairs(checks) do
        local role=P.describe(check).role
        assert(not role or role=="argument",symbol.id.."."..key.." requires explicit "..tostring(role).." handling")
    end
    local input=P.inputs(checks)
    local operation=proposal(symbol,input,implement)
    local names=D.parameters(input.params)
    local function forward(use,_,get)
        local args={}
        for i,key in ipairs(names) do args[i]=get(key) end
        return operation.invoke(unpackValues(args))
    end
    local compose=composition({[symbol]={build=forward}},verified)
    local function assemble(scope,name,role,consume)
        local uses=compose(tool,scope.owner,role,nil,scope)
        if operation.operation.result and not consume then
            for i,call in ipairs(uses) do uses[i]=a.discard(call) end
        end
        return parent(scope,name,role,uses,consume)
    end
    operation.command=boundary.method(symbol.name..":command",function(_,graph,name,owner,role,consume)
        assert(type(name)=="string" and name~="","expected a command name")
        assert(consume==nil or type(consume)=="function","expected a result consumer")
        assert(not consume or operation.operation.result,"expected a result from "..symbol.id)
        return transaction.scoped(graph,owner,assemble,name,role,consume)
    end)
    return operation
end
