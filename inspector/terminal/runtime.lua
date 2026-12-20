-- Load a game's normal entry point without installing LÖVE callbacks.
-- Capture one rulebook for validation and execution in an isolated match.
local Q = require("qntk")
local Source = require("inspector.strata.source")
local Draft = require("inspector.strata.draft")

local function loadGame()
    local application
    local entrypoint = assert(loadfile("main.lua"))
    local run = Q.run
    Q.run = function(app) application = app end
    local ok, entry = pcall(entrypoint, "qntk.browse")
    Q.run = run
    if not ok then error(entry, 0) end
    if application then return application.game.rules, application.game end
    assert(type(entry) == "function", "Expected qntk.run or a rulebook factory from main.lua")
    return entry
end

local function loadRules()
    local factory, game = loadGame()
    local spec
    local function assemble()
        spec = factory()
        return spec
    end

    local library = assert(os.getenv("QNTK_STRATA"))
    local valid, errors = Q.strata.check(library, assemble)
    if not valid or spec.declarationsOnly then return Draft.new(spec, errors) end

    local source = Source.new()
    if game then
        local function rules(initial)
            if initial ~= nil then return factory(initial) end
            return spec
        end
        local hosted = setmetatable({rules = rules}, {__index = game})
        local match, why = source:open(Q.match, hosted, {library = library, backend = Q.memoria.memory()})
        assert(match, why)
    else
        source:attach(Q.strata.open(library, spec), spec)
    end
    return source
end

return function()
    local ok, source = pcall(loadRules)
    if ok then return source end
    return Draft.new(nil, {{code = "load", message = tostring(source)}})
end
