-- Give game authors typed constructors backed by Strata declarations.
-- Definitions have nominal identity. Each action use carries its own arguments.
local Symbols = require("lua.standard.symbols")
local args = require("lua.authoring.arguments")
local P = require("qntk.authoring.parameter")
local record,verified = Symbols.expansions("action use",nil,true)
local sequence = require("lua.sequence")
local reserved = {name=true,id=true,kind=true,extends=true,definition=true}

local function schema(parent,fields)
    local checks = {}
    for key,check in pairs(parent or {}) do checks[key] = check end
    for key,check in pairs(fields) do
        assert(type(key)=="string" and not reserved[key] and not checks[key],"invalid parameter "..tostring(key))
        assert(type(check)=="function","expected a parameter check for "..key)
        if key~="build" then checks[key] = check end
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
        local inputs = {}
        for key,check in pairs(checks) do inputs[key] = P.describe(check) end
        return {symbol=symbol,inputs=inputs}
    end
    return tool
end

local function concept(symbol,checks)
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
            return assert(codes[item],"unregistered "..symbol.name)
        end
        local function definitions()
            local result = {}
            for id,item in ipairs(items) do result[id] = item end
            return result
        end
        return args.exports(symbol.name.." catalog.",{code=code,items=definitions})
    end
    local function construct(_,name)
        assert(type(name)=="string",symbol.name.." expected a definition name")
        return args.call(name,function(values)
            local contract = validate(checks,values,name)
            contract.extends = symbol
            return Symbols.define("Concept",name,contract)
        end)
    end
    args.exports(symbol.name..":",tool,true)
    return setmetatable(tool,{__call=args.method(symbol.name,construct)})
end

-- The parameter checker already owns the scalar type. Strata validates
-- literal values and links Symbols.argument reads to the actual call site.
local function declaration(name,checks,parent)
    local contract = {extends=parent,literals={}}
    for key,check in pairs(checks) do
        local info = P.describe(check)
        if info.literal then
            contract.literals[key] = info.literal
            if info.omittable then
                contract.optionalLiterals = contract.optionalLiterals or {}
                contract.optionalLiterals[key] = true
            end
        end
    end
    return Symbols.define("Action",name,contract)
end

local function application(scope,site,role,use,context)
    local values = {}
    for key in pairs(use.definition.literals) do values[key] = use[key] end
    local bind = scope:application(site,use.definition,{role=role,values=values})
    bind(site,role)
    return scope:arguments(site,context)
end

-- The enclosing composition can bind a shared consequence before lowering.
-- This keeps site naming in one place for both the builder and its parent.
local function expand(builder,use,context,assemble,path,derive)
    local function checked(fn,...)
        local ok,result = pcall(fn,...)
        if not ok then error(path.." ("..use.definition.name.."): "..tostring(result),0) end
        return result
    end
    local part = checked(builder,use,context,derive)
    assert(part~=nil,path.." missing result from "..use.definition.name)
    if assemble then
        part = checked(assemble,part,use,derive)
        assert(part~=nil,path.." missing assembled result")
    end
    verified(use)
    return part
end

-- A family owns its specializations. Sharing a name with another family
-- never makes one of its uses a valid input to this builder.
local function action(symbol,checks,builders,build)
    local tool = constructor(symbol,checks)
    builders[symbol] = {build=build}
    function tool:define(child)
        return args.call(child,function(fields)
            local parameters = schema(checks,fields)
            local derived = declaration(child,parameters,symbol)
            return action(derived,parameters,builders,fields.build or build)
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
    function tool:compose(owner,role,context,scope,assemble)
        assert(assemble==nil or type(assemble)=="function","expected an application builder")
        local items = sequence(owner[role],role)
        scope = scope or Symbols.catalog():scope(owner)
        assert(scope.owner==owner,"expected a scope for "..owner.name)
        local parts = {}
        for i,item in ipairs(items) do
            local site = tool:site(role,i)
            local path = owner.name.."."..site
            local use = tool.check(item,path)
            local builder = assert(builders[use.definition].build,path.." missing builder for "..use.definition.name)
            local derive = application(scope,site,role,use,context)
            local part = expand(builder,use,context,assemble,path,derive)
            parts[i] = scope:lower(part,site)
        end
        return parts
    end
    local function construct(_,input)
        local use = validate(checks,input,symbol.name)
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

local function Action(name)
    return args.call(name,function(fields)
        local checks = schema(nil,fields)
        return action(declaration(name,checks),checks,{},fields.build)
    end)
end

return args.exports("Q.",{Concept=Concept,Action=Action})
