-- Give game authors typed constructors backed by Strata declarations.
-- Definitions have nominal identity. Each action use carries its own arguments.
local Symbols = require("lua.standard.symbols")
local args = require("lua.authoring.arguments")
local P = require("lua.standard.authoring.parameter")
local Contract = require("lua.standard.authoring.contract")
local record,verified = Symbols.expansions("action use",nil,true)
local composition = require("lua.standard.symbols.composition")
local sequence = require("lua.sequence")
local reserved = {name=true,id=true,kind=true,extends=true,definition=true}

local function schema(parent,fields,action)
    local checks = {}
    for key,check in pairs(parent or {}) do checks[key] = check end
    for key,check in pairs(fields) do
        assert(type(key)=="string" and not reserved[key] and not checks[key],"invalid parameter "..tostring(key))
        if not (action and key=="contract" and type(check)=="table") then
            assert(type(check)=="function","expected a parameter check for "..key)
            if key~="build" then checks[key] = check end
        end
    end
    return checks
end

local function validate(checks,values,path)
    assert(type(values)=="table",path.." expected a table")
    for key in pairs(values) do
        assert(checks[key],path.." unknown parameter "..tostring(key))
    end
    local result = {}
    for key,check in pairs(checks) do
        result[key] = check(values[key],path.."."..key)
    end
    return result
end

local function matches(symbol,base)
    while Symbols.is(symbol) do
        if symbol==base then return true end
        symbol = symbol.extends
    end
    return false
end

local function constructor(symbol,checks)
    local tool = {symbol=symbol}
    function tool:describe()
        local info = symbol.interface or {inputs=Contract.inputs(checks)}
        info.symbol = symbol
        return info
    end
    return tool
end

local function concept(symbol,checks,things)
    local tool = constructor(symbol,checks)
    function tool.check(value,path)
        assert(matches(value,symbol),path.." expected "..symbol.name)
        return value
    end
    -- Codes are supplied by the game and survive declaration reordering.
    function tool:catalog(declarations)
        local codes,items = {},{}
        for id,item in ipairs(sequence(declarations,symbol.name.." codes")) do
            tool.check(item,symbol.name.."["..id.."]")
            assert(not codes[item],"duplicate code for "..item.name)
            items[id],codes[item] = item,id
        end
        local function code(item)
            return (assert(codes[item],"unregistered "..symbol.name))
        end
        local function definitions()
            local result = {}
            for id,item in ipairs(items) do result[id] = item end
            return result
        end
        return args.exports(symbol.name.." catalog.",{code=code,items=definitions})
    end
    if things then things(tool) end
    local function construct(_,name)
        assert(type(name)=="string",symbol.name.." expected a definition name")
        return args.call(name,function(values)
            local contract = validate(checks,values,name)
            contract.extends = symbol
            if things then return require("lua.symbol").thing(name,contract) end
            return Symbols.define("Concept",name,contract)
        end)
    end
    args.exports(symbol.name..":",tool,true)
    return setmetatable(tool,{__call=args.method(symbol.name,construct)})
end

-- The parameter checker already owns the scalar type. Strata validates
-- literal values and links Symbols.argument reads to the actual call site.
local function declaration(name,checks,parent,spec)
    local contract = {extends=parent,literals={},interface=Contract.describe(checks,spec)}
    for key,check in pairs(checks) do
        local info = P.describe(check)
        if info.literal and info.role~="setup" then
            contract.literals[key] = info.literal
            contract.literalConstraints = contract.literalConstraints or {}
            contract.literalConstraints[key] = info
            if info.omittable then
                contract.optionalLiterals = contract.optionalLiterals or {}
                contract.optionalLiterals[key] = true
            end
        end
    end
    return Symbols.define("Action",name,contract)
end

-- A family owns its specializations. Sharing a name with another family
-- never makes one of its uses a valid input to this builder.
local function action(symbol,checks,builders,build,spec)
    local tool = constructor(symbol,checks)
    builders[symbol] = {build=build,contract=spec}
    function tool:define(child)
        return args.call(child,function(fields)
            local parameters = schema(checks,fields,true)
            local contract = Contract.extend(spec,type(fields.contract)=="table" and fields.contract)
            local derived = declaration(child,parameters,symbol,contract)
            return action(derived,parameters,builders,fields.build or build,contract)
        end)
    end
    function tool.check(use,path)
        assert(type(use)=="table",path.." expected "..symbol.name)
        local ref = use.definition
        assert(matches(ref,symbol) and builders[ref],path.." expected "..symbol.name)
        assert(verified(use),path.." expected a constructed "..ref.name)
        return use
    end
    function tool:site(role,index)
        assert(type(role)=="string" and role~="" and type(index)=="number"
            and index>=1 and index%1==0,"expected an ordered action use")
        return role.."."..index
    end
    tool.compose = composition(builders,verified)
    function tool:operation(implement)
        assert(not build and not (spec and next(spec.outputs)),symbol.id.." already supplies a builder contract")
        return require("lua.standard.authoring.operation")(self,checks,verified,implement)
    end
    local function construct(_,input)
        local use = validate(checks,input,symbol.name)
        Contract.validate(spec,use,symbol.name)
        use.definition = symbol
        return record(use)
    end
    args.exports(symbol.name..":",tool,true)
    return setmetatable(tool,{__call=args.method(symbol.name,construct)})
end

local function Concept(name)
    return args.call(name,function(fields)
        assert(not fields.build,"build belongs to an action")
        return concept(Symbols.define("Concept",name),schema(nil,fields))
    end)
end

-- A Thing is a nominal Concept owned by this game's catalog.
local function Thing(game,name)
    return args.call(name,function(fields)
        assert(not fields.build,"build belongs to an action")
        assert(fields.classification==nil,"reserved Thing field classification")
        local family = require("lua.symbol").thing(name,{})
        return concept(family,schema(nil,fields),require("lua.standard.authoring.thing")(game))
    end)
end

local function Action(name)
    return args.call(name,function(fields)
        local checks = schema(nil,fields,true)
        local spec = Contract.extend(nil,type(fields.contract)=="table" and fields.contract)
        return action(declaration(name,checks,nil,spec),checks,{},fields.build,spec)
    end)
end

return args.exports("S.",{Concept=Concept,Thing=Thing,Action=Action})
