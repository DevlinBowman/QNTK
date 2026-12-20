-- Bridge trusted Lua hosts to the same C header used by native callers. No Lua behavior runs inside a match.
local ffi = require("ffi")
local path = debug.getinfo(1, "S").source:sub(2):match("^(.*)lua/strata.lua$")
local file = assert(io.open(path .. "include/strata.h", "r"))
local header = file:read("*a")
file:close()
ffi.cdef(assert(header:match("typedef struct st_game.-st_at%b();")))

local result=require("lua.query_result")
local records = require("lua.records")
local Session = {Std=require("lua.standard")}
Session.Concept = Session.Std.Concept
local libraries = {} -- A function pointer held by a pending finalizer must keep its library loaded.
Session.__index = Session

local function number(value)
    if type(value) == "boolean" then return value and 1 or 0 end
    assert(type(value) == "number" and value == math.floor(value)
        and value >= -2147483648 and value <= 2147483647, "expected a signed 32-bit integer")
    return value
end

local function ok(lib, status)
    if status == 0 or status == nil then error(ffi.string(lib.st_error()), 3) end
    return status
end

local function wrap(lib, handle, signatures)
    return setmetatable({lib = lib, handle = ffi.gc(ok(lib, handle), lib.st_close),signatures=signatures}, Session)
end

-- Construction can fail before there is a live session to own a report.
function Session.last_diagnostic(library)
    local lib=assert(libraries[library],"unknown library")
    return require("lua.diagnostics").latest(lib)
end

local admission=require("lua.admission")
local function load_library(library)
    libraries[library] = libraries[library] or ffi.load(library)
    return libraries[library]
end

function Session.open(library,spec)
    local lib=load_library(library)
    local handle=admission.open(lib,spec,number)
    return wrap(lib,handle,require("lua.inputs").reader(spec.definitions,spec.records))
end

function Session.check(library,spec,onError,onWarning)
    return admission.check(load_library(library),spec,number,onError,onWarning)
end

function Session:explore(model,limits)
    return require("lua.analysis.explore")(self,model,limits or {})
end

function Session:retention() return require("lua.retention").report(self) end
function Session:storage() return require("lua.retention").storage(self,ok) end
function Session:field_retention(field) return require("lua.retention").field(self,field,ok) end
function Session:shared_rows() return tonumber(self.lib.st_shared_rows(self.handle)) end
function Session:fork() return wrap(self.lib, self.lib.st_fork(self.handle),self.signatures) end
function Session:revision() return tonumber(self.lib.st_revision(self.handle)) end
function Session:size() return tonumber(self.lib.st_size(self.handle)) end

function Session:produces(operation)
    return require("lua.outcomes").public(self, operation)
end

function Session:consequences(operation)
    return require("lua.outcomes").edges(self, operation)
end

function Session:defines(operation)
    local name=self.signatures:program(operation)
    return self.signatures.signatures[name]~=nil
end

function Session:event(position)
    local out=ffi.new("st_event[1]")
    ok(self.lib,self.lib.st_event_at(self.handle,number(position or self:size()),out))
    return out[0]
end

function Session:position(event)
    local out=ffi.new("uint64_t[1]")
    ok(self.lib,self.lib.st_event_position(self.handle,number(event),out))
    return tonumber(out[0])
end

function Session:packet_of(event)
    local out=ffi.new("st_event[1]")
    ok(self.lib,self.lib.st_event_packet(self.handle,number(event),out))
    return out[0]
end

function Session:work_of(event)
    local out=ffi.new("st_event[1]")
    ok(self.lib,self.lib.st_event_work(self.handle,number(event),out))
    return out[0]
end

function Session:context(event)
    local c=ffi.new("st_context")
    local links=ffi.new("st_event[2]")
    ok(self.lib,self.lib.st_event_lineage(self.handle,number(event),c,links,links+1))
    return {packet=links[0],work=links[1],action=c.action,chain=c.chain,
        action_finish=c.action_finish,chain_finish=c.chain_finish,
        publication=c.publication,ordinal=c.ordinal,count=c.count}
end

function Session:group_member(group,ordinal)
    local out=ffi.new("st_event[1]")
    ok(self.lib,self.lib.st_group_member(self.handle,number(group),number(ordinal),out))
    return out[0]
end

local function parameters(args)
    local values = ffi.new("int32_t[?]", math.max(1, #args))
    for i = 1, #args do values[i - 1] = number(args[i]) end
    return values
end

local function queryItems(self,actor,name,args)
    local n = ffi.new("uint32_t[1]")
    local values = parameters(args)
    local function read(out, capacity)
        ok(self.lib, self.lib.st_query_items(self.handle,number(actor),name,values,#args,out,capacity,n))
    end
    read(nil,0)
    if n[0]==0 then return {} end
    local items,result = ffi.new("int32_t[?]",n[0]),{}
    read(items,n[0])
    for i=1,n[0] do result[i]=items[i-1] end
    return result
end

function Session:query_items(actor,name,args)
    return queryItems(self,actor,self.signatures:arguments(name,args))
end

function Session:query(actor,name,args)
    name,args=self.signatures:arguments(name,args)
    if result.collection(self.signatures.outputs[name]) then return queryItems(self,actor,name,args) end
    local out = ffi.new("int32_t[1]")
    ok(self.lib, self.lib.st_query(self.handle, number(actor), name, parameters(args), #args, out))
    return out[0]
end

function Session:inputs(row,format)
    return self.signatures:read(self,row,format)
end

function Session:get(id, key, position)
    local out = ffi.new("int32_t[1]")
    ok(self.lib, self.lib.st_at(self.handle, position or self:size(), number(id), key, out))
    return out[0]
end

function Session:entry(position)
    local row = ffi.new("st_row[1]")
    ok(self.lib, self.lib.st_read(self.handle, position, row))
    local e, value = row[0], ffi.new("int32_t[1]")
    local args = {}
    for i = 1, e.argc do
        ok(self.lib, self.lib.st_argument(self.handle, position, i - 1, value))
        args[i] = value[0]
    end
    return { position = position, revision = tonumber(e.revision), parent = tonumber(e.parent),
        reference = tonumber(e.reference), actor = e.actor, subject = e.subject, kind = ffi.string(e.kind), name = ffi.string(e.name),
        member = ffi.string(e.member), before = e.before, after = e.after, args = args }
end

require("lua.history")(Session)
Session.filter = require("lua.standard.selection.world").read
records.install(Session,ok)
require("lua.decisions")(Session, ok, number, parameters)
require("lua.interaction")(Session, wrap, ok, number)
return Session
