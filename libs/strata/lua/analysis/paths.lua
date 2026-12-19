-- Translate native path findings into author-facing warnings. The declaring
-- policy supplies the public label for a generated ranking query.
local ffi=require("ffi")

local function describe(row,policies)
    local owner=ffi.string(row.operation)
    if row.kind==ffi.C.ST_UNREACHABLE_ABILITY then
        return {code="logic.unreachable_ability",operation=owner,
            message="No command or interrupt in this rulebook can reach Ability "..owner..".",
            hint="Check its entry command, reaction or dispatch route in the assembled game."}
    end
    local name=ffi.string(row.constraint)
    if row.kind==ffi.C.ST_MISSING_ROUTE_KEY then
        return {code="logic.missing_route_key",operation=owner,constraint=name,key=row.key,
            message=owner.." requests key "..row.key.." from "..name..", which has no such route.",
            hint="Register the target with D.route or correct the key at this call."}
    end
    assert(row.kind==ffi.C.ST_UNRANKED_WORK,"unknown path finding")
    local policy,via=policies[owner] or owner,ffi.string(row.via)
    return {code="logic.unranked",operation=policy,constraint=name,via=via,
        message=via.." can schedule "..name..", which has no rank in "..policy..".",
        hint="Add a tier for this operation if it can be pending when the policy runs."}
end

return function(lib,handle,book,warn)
    local n=ffi.new("uint32_t[1]")
    local function read(rows,capacity)
        if lib.st_check_paths(handle,rows,capacity,n)==0 then error(ffi.string(lib.st_error())) end
    end
    read(nil,0)
    if n[0]==0 then return end
    local rows=ffi.new("st_path_issue[?]",n[0])
    read(rows,n[0])
    local policies={}
    for _,definition in ipairs(book.definitions) do
        if definition.resolution then policies[definition.name]=definition.resolution.name end
    end
    for i=0,n[0]-1 do warn(describe(rows[i],policies)) end
end
