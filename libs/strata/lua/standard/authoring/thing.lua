-- Bind named definitions in a game's own catalog. Construct dependent
-- references on demand and publish all names only after validation.
local ordered = require("lua.standard.symbols.order")
local symbols = require("lua.symbol")

local function resolveAll(owner, construct, data, keys, prepare, configure)
    local bound,visiting = {},{}
    local function resolve(name)
        if bound[name] then return bound[name] end
        assert(data[name] ~= nil, owner .. " references unknown " .. tostring(name))
        assert(not visiting[name],"circular definition at "..name)
        visiting[name] = true
        local fields = symbols.snapshot(data[name])
        if prepare then fields = prepare(name,fields,resolve) end
        if configure then configure(name,fields) end
        bound[name] = construct(name, fields)
        visiting[name] = nil
        return bound[name]
    end
    for _,name in ipairs(keys) do resolve(name) end
    return bound
end

local function attach(game)
    assert(type(game)=="table" and game.api==symbols and game.declareAll,"expected a game catalog")
    return function(tool)
        local names,source,convert
        local function construct(name, fields)
            return tool(name)(fields)
        end

        function tool:defineAll(data,prepare,less)
            assert(not names and not game.thingsLinked,"Thing definitions already bound")
            assert(type(data)=="table","expected named Thing definitions")
            local keys = ordered(data)
            for _,key in ipairs(keys) do
                assert(type(key)=="string" and type(data[key])=="table","expected a named Thing definition")
                assert(key~="thingsLinked" and key~="thingTypes" and game[key]==nil,"duplicate game name "..key)
            end
            if less then table.sort(keys,less) end
            local bound = resolveAll(self.symbol.name, construct, data, keys, prepare)
            names,source,convert = keys,symbols.snapshot(data),prepare
            for _,key in ipairs(keys) do game[key] = bound[key] end
            game.thingTypes = game.thingTypes or {}
            game.thingTypes[#game.thingTypes+1] = self
            return self
        end

        function tool:variant(configure)
            assert(names and not game.thingsLinked,"expected unlinked Thing definitions")
            assert(type(configure)=="function","expected a variant function")
            local bound = resolveAll(self.symbol.name, construct, source, names, convert, configure)
            for _,key in ipairs(names) do game[key] = bound[key] end
        end

        -- Variants can replace a declaration until the graph consumes it.
        -- Reuse the Concept catalog for ordered access and nominal lookups.
        local catalog
        local function current()
            local entries = {}
            for i,name in ipairs(assert(names,"missing Thing definitions")) do
                local item = tool.check(game[name],name)
                assert(item.name==name,"mismatched Thing "..name)
                entries[i] = item
                if game.thingsLinked then assert(game.ids[item.id]==item,"changed linked Thing "..name) end
            end
            if not catalog and game.thingsLinked then catalog=tool:catalog(entries) end
            return catalog or tool:catalog(entries)
        end
        function tool:items() return current().items() end
        function tool:code(item) return current().code(item) end
    end
end

return {attach = attach, resolve = resolveAll}
