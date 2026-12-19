-- Assemble one rulebook from ordered fragments. Resolve deferred definitions
-- only after all fragments have supplied their records and declarations.
local Symbol=require("lua.symbol")
local arguments=require("lua.authoring.arguments")
local sequence=require("lua.sequence")
local ownership=require("lua.standard.composition.ownership")
local linking=require("lua.standard.composition.linking")

-- A capture can depend on a named rule supplied by an enclosing fragment.
-- Preserve registration order for all other rules, including other listeners.
local function placeRule(rules,rule)
    if rule.beforeRule then
        for index,other in ipairs(rules) do
            if other.name==rule.beforeRule then
                table.insert(rules,index,rule)
                return
            end
        end
    end
    rules[#rules+1]=rule
end

-- A self-contained declaration supplies its own program or library. Keep
-- builders that need match-specific arguments explicit at their call sites.
local function fragment(piece)
    if not Symbol.is(piece) then return piece end
    assert(piece.build,"expected executable declaration "..piece.id)
    local built=piece:build()
    assert(type(built)=="table" and not Symbol.is(built),"expected rulebook fragment from "..piece.id)
    if built.name and (built.body or built.kind=="fact") and built.kind then
        return {definitions={built}}
    end
    assert(built.definitions or built.rules or built.fields or built.routes or built.takebacks or built.records or built.expose,
        "expected rulebook fragment from "..piece.id)
    return built
end

return function(setup, ...)
    local shared={}
    setup=fragment(setup)
    local output = {entities=setup.entities,seed=setup.seed,fields={},expose={},definitions={},rules={},routes={},records={}}
    for _, entry in ipairs(arguments.pack("rulebook fragments",setup,...)) do
        local piece=fragment(entry)
        if piece.history then
            assert(not output.history,"duplicate history policy")
            output.history=piece.history
        end
        for _,def in ipairs(sequence(piece.definitions or {},"definitions")) do
            ownership.append(output.definitions,shared,def)
        end
        for _, family in ipairs({"fields","routes"}) do
            for _, item in ipairs(sequence(piece[family] or {},family)) do table.insert(output[family], item) end
        end
        for _,rule in ipairs(sequence(piece.rules or {},"rules")) do placeRule(output.rules,rule) end
        for name,scope in pairs(piece.takebacks or {}) do
            output.takebacks=output.takebacks or {}
            assert(not output.takebacks[name],"duplicate takeback "..name)
            output.takebacks[name]=scope
        end
        for collection,rows in pairs(piece.records or {}) do
            local target=output.records[collection] or {}
            output.records[collection]=target
            for key,row in pairs(rows) do
                ownership.record(target,collection,key,row)
            end
        end
        for name, visibility in pairs(piece.expose or {}) do
            assert(not output.expose[name], "duplicate projection "..name)
            output.expose[name] = visibility
        end
    end
    if output.records.SymbolCatalog then
        return require("lua.standard.symbols.records").composed(output)
    end
    linking.resolve(output)
    return output
end
