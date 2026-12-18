-- Bind host inspection needs to native admission. The frozen compiler report is also available after restore.
local ffi=require("ffi")
local sequence=require("lua.sequence")
local M={}

local function name(value)
    if type(value)=="table" then value=value.name end
    assert(type(value)=="string" and not value:find("%z"),"expected a history name")
    return value
end

function M.declare(lib,game,policy,ok)
    if not policy then return end
    local function add(option,key,value)
        ok(lib,lib.st_history(game,option,name(key),value and name(value) or ""))
    end
    local valid={mode=true,fields=true,collections=true,roots=true,periods=true,retain=true,limits=true}
    for key in pairs(policy) do assert(valid[key],"unknown history setting "..key) end
    add("mode",assert(policy.mode,"expected a history mode"))
    if policy.collections~=nil then add("collections",policy.collections) end
    if policy.fields~=nil then
        for _,key in ipairs(sequence(policy.fields,"history fields")) do add("field",key) end
    end
    if policy.roots then
        assert(#sequence(policy.roots,"match roots")>0,"expected match roots")
        for _,key in ipairs(policy.roots) do add("root",key) end
    end
    for key,period in pairs(policy.periods or {}) do
        add("begin",key,assert(period.begins,"missing period opening"))
        add("end",key,assert(period.ends,"missing period settlement"))
    end
    for key,period in pairs(policy.retain or {}) do add("retain",key,period) end
    for key,period in pairs(policy.limits or {}) do add("limit",key,period) end
end

function M.report(s)
    local row=ffi.new("st_retention[1]")
    local report={}
    for i=0,s.lib.st_retention_count(s.handle)-1 do
        assert(s.lib.st_retention_at(s.handle,i,row)~=0)
        local r=row[0]
        report[ffi.string(r.name)]={lifetime=ffi.string(r.lifetime),reason=ffi.string(r.reason),
            transient=r.transient~=0,reachable=r.reachable~=0}
    end
    return report
end
function M.storage(s,ok)
    local out=ffi.new("st_storage_info[1]")
    ok(s.lib,s.lib.st_storage(s.handle,out))
    local report={}
    for _,key in ipairs({"handles","expired","pending","distinct","writes","deltas","changes"}) do
        report[key]=tonumber(out[0][key])
    end
    return report
end

function M.field(s,field,ok)
    local deltas,changes=ffi.new("int32_t[1]"),ffi.new("int32_t[1]")
    ok(s.lib,s.lib.st_field_retention(s.handle,name(field),deltas,changes))
    return {deltas=deltas[0]~=0,changes=changes[0]~=0}
end
return M
