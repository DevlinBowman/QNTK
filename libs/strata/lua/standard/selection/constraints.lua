-- Own selector constraints at setup and inspection. Inline predicates
-- compile to programs while named references remain visible dependencies.
local S=require("lua.standard.symbols")
local criterion = require("lua.standard.selection.criterion")
local M={}

-- Owned zones and indexed relations already supply an anchor and result.
local function members(source)
    if S.is(source,"Zone") or S.is(source,"Relation") then
        return assert(source.members,"relationship has no indexed members")
    end
    return source
end

M.members=members

function M.apply(spec,filters,parent)
    local allowed={origin=true,via=true,requires=true,excludes=true,concept=true,relation=true,relativeTo=true,record=true,where=true}
    for key,value in pairs(filters or {}) do
        assert(allowed[key],"unknown filter constraint "..key)
        spec[key]=value
    end
    if spec.excludes ~= nil then criterion.check(spec.excludes) end
    if spec.requires and type(spec.requires) ~= "function" and not S.is(spec.requires, "Query") then
        criterion.check(spec.requires)
    end
    if spec.origin~=nil then
        assert(spec.origin==true and spec.anchor and not parent,"expected an anchored source query")
        spec.anchor=nil
    end
    if spec.via then
        assert(parent,"via requires an existing filter")
        local endpoint=spec.via.owner or spec.via.from or spec.via.anchor
        spec.via=members(spec.via)
        assert(S.is(spec.via,"Query") and spec.via.result,"expected an ordered relationship")
        local base=spec.result
        while endpoint and base and base~=endpoint do base=base.extends end
        assert(base,"relationship does not accept parent type")
        spec.result=spec.via.result
    end
    assert(not spec.relativeTo or spec.relation,"relativeTo requires a relation")
    if spec.where~=nil then
        assert(S.is(spec.where,"Query") or type(spec.where)=="function","expected a filter predicate")
    end
end

-- The caller supplies detached top-level fields. A nested record clause
-- still belongs to the declaration and can be reused by another selector.
function M.describe(fields)
    for _,key in ipairs({"requires","where"}) do
        if type(fields[key])=="function" then fields[key]=true end
    end
    if fields.record and type(fields.record.where)=="function" then
        local clause={}
        for key,value in pairs(fields.record) do clause[key]=value end
        clause.where=true
        fields.record=clause
    end
end

return M
