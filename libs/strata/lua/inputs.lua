-- Use the same admitted signatures for named host calls and historical reads.
-- Branches share the frozen names and types, never the caller's input tables.
local sequence=require("lua.sequence")
local symbol=require("lua.symbol")
local result=require("lua.query_result")
local I={}

function I.signature(params)
    return (params or ""):gmatch("([%w_.]+):([%w_]+)")
end

local function parameterNames(params,types)
    local keys={}
    for key,kind in I.signature(params) do
        keys[#keys+1]=key
        if types then types[key]=kind end
    end
    return keys
end

function I.parameters(params)
    return parameterNames(params)
end

-- Order named inputs by their declaration. False is a supplied
-- value. Reject misspelled fields even if every required field is present.
function I.pack(keys,fields,label,values,known)
    if not known then
        known={}
        for _,key in ipairs(keys) do known[key]=true end
    end
    for key in pairs(fields) do
        assert(known[key],"unexpected "..label.." "..tostring(key))
    end
    values=values or {}
    for _,key in ipairs(keys) do
        assert(fields[key]~=nil,"missing "..label.." "..key)
        values[#values+1]=fields[key]
    end
    return values
end

local function detached(session,kind,value)
    if result.collection(kind) then return session:items(value) end
    return value
end

local Reader={}
Reader.__index=Reader

function I.reader(definitions,records)
    local self=setmetatable({signatures={},symbols={},outputs={},owners=symbol.programs(definitions)},Reader)
    self.occurrences = {}
    for name,row in pairs(records and records.SymbolProgram or {}) do self.symbols[name]=row.id end
    for _,def in ipairs(definitions) do
        self.signatures[def.name]=def.params or ""
        if def.kind == "fact" and def.context then self.occurrences[def.name] = true end
        if def.result and def.result~="void" then self.outputs[def.name]=def.result end
    end
    return self
end

local function schema(reader,name)
    local entry=assert(reader.signatures[name],"undeclared input source "..tostring(name))
    if type(entry)=="string" then
        local types={}
        entry={keys=parameterNames(entry,types),types=types}
        reader.signatures[name]=entry
    end
    return entry
end

function Reader:program(operation)
    local name=symbol.programName(self.owners,operation)
    assert(not name:find("%z"),"invalid operation name")
    return name
end

-- A generated helper can share an owner while keeping its own name.
-- Return a symbol only when it addresses the exact program in the row.
function Reader:reference(name)
    local owner = self.owners[name]
    if owner and owner.name == name then return owner end
    return name
end

function Reader:inputType(operation, key)
    return schema(self, self:program(operation)).types[key]
end

function Reader:arguments(operation,args)
    local name=self:program(operation)
    if args==nil then return name,{} end
    if type(args)=="table" and type(next(args))=="string" then
        local params=schema(self,name)
        return name,I.pack(params.keys,args,name.." argument",nil,params.types)
    end
    return name,sequence(args,"arguments")
end

function Reader:change(session,row)
    local kind
    if row.kind=="write" then kind=session:projection_kind(row.name)
    else kind=assert(schema(self,row.name).types[row.member],"unknown changed parameter") end
    return detached(session,kind,row.before),detached(session,kind,row.after)
end

local operations={begin=true,admitted=true,finish=true,fact=true,enqueue=true,copy=true,resolve=true,
    cancel=true,withdraw=true,attempt=true,denied=true,veto=true,unavailable=true,["repeat"]=true,
    retract=true,retracted=true}

function Reader:hasInputs(row)
    return operations[row.kind]==true
end

function Reader:read(session,row,format)
    assert(row.kind==nil or self:hasInputs(row),"expected operation inputs")
    local params=schema(self,row.name)
    assert(#params.keys==#row.args,"mismatched inputs for "..row.name)
    local inputs={}
    for i,key in ipairs(params.keys) do
        local value=row.args[i]
        if format=="occurrence" then value=detached(session,params.types[key],value) end
        inputs[key]=value
    end
    if format=="occurrence" and row.kind=="finish" and self.outputs[row.name] then
        return inputs,self.symbols[row.name],detached(session,self.outputs[row.name],row.after)
    end
    if format then return inputs,self.symbols[row.name] end
    return inputs
end

return I
