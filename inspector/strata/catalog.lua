-- Collect the names and contracts already passed to Strata at setup.
-- Do not invoke a rule factory again or keep executable rule bodies.
local Rows = require("inspector.inspection.rows")
local purpose = require("inspector.strata.purpose")

return function(spec)
    local fields,definitions,rules = {},{},{}
    for _,f in ipairs(spec.fields or {}) do
        fields[f[1]] = {type=f[2],default=f[3],claim=f.claim,requires=f.requires,
            exposure=spec.expose and spec.expose[f[1]]}
    end
    local programs = spec.records and spec.records.SymbolProgram or {}
    for _,d in ipairs(spec.definitions) do
        definitions[d.name] = {kind=d.kind,parameters=d.params or "",result=d.result or "void",
            scope=d.scope,exported=d.exported}
        local owner = programs[d.name]
        if owner then definitions[d.name].declaration = owner.id end
    end
    purpose(spec, definitions)
    for name, zone in pairs(spec.records and spec.records.Zone or {}) do
        local field = fields[zone.field]
        if field and zone.owner and zone.accepts and field.type == "list" then
            field.Purpose = ("Stores the ordered %s list for each %s in %s."):format(
                zone.accepts, zone.owner, name)
        end
    end
    local origins, references = require("inspector.strata.origins")(spec, definitions, fields)
    local content = require("lua.standard.content")
    for _,row in ipairs(content.describe(spec,{semantics=true,occurrences=true})) do
        definitions[row.name].contract = row
    end
    for _,r in ipairs(spec.rules or {}) do
        rules[r.name] = {on=r.on,phase=r.phase}
    end
    return {origins=origins,references=references,Fields=fields,Definitions=definitions,Rules=rules,
        names=Rows.keys(fields),collections=Rows.keys(spec.records or {})}
end
