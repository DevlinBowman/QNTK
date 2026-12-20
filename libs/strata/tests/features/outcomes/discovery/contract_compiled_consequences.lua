-- A survey chooses one sensor. Compare a draft, a frozen game and the
-- observations actually earned by one survey, even after an edit or replay.
local a = require("lua.author")
local D = require("lua.standard.definition")
local C = require("lua.standard.content")
local S = require("lua.strata")
local check = require("tests.contracts.check")
local lib = assert(arg[1])

local function observation(name)
    return D.context(D.fact(name, "tile:ref depth:int"), {
        tile = {role = "subject"}, depth = {role = "quantity"},
    })
end

local function record(name)
    return a.emit(name, a.actor(), 3)
end

local function book(key, mode)
    local scan = D.procedure("Survey", "sensor:int", {
        a.discard(a.permits("Trial")),
        a.dispatch("Sensors", key),
        a.invoke("OtherSurvey"),
        a.invoke("SeparateChain"),
        a.queue(a.actor(), "Deferred"),
    })

    return {
        entities = {{id = 1}}, fields = {{"observations", "int", 0}}, history = {mode = mode},
        routes = {D.route("Sensors", 0, "Surface"), D.route("Sensors", 1, "Underwater")},
        definitions = {
            observation("Mapped"), observation("Sounded"), observation("Located"), observation("Outside"),
            D.fact("Signal", ""),
            D.procedure("Surface", "", {a.together({record("Mapped"), a.emit("Signal")})}),
            D.procedure("Underwater", "", {a.discard(a.publish("Sounded", a.actor(), 8))}),
            D.procedure("Trial", "", {record("Outside")}),
            D.procedure("Deferred", "", {record("Outside")}),
            D.scope(D.procedure("OtherSurvey", "", {record("Outside")}), "action"),
            D.scope(D.procedure("SeparateChain", "", {record("Outside")}), "chain"),
            D.asAction(scan, true),
            D.export(D.procedure("Remember", "n:int", {a.set(a.actor(), "observations", a.arg("n"))})),
            D.command("Start", "sensor:int", {a.invoke("Explore", a.arg("sensor"))}),
        },
        rules = {
            D.rule("after", "Recognize", "Signal", {record("Located")}),
            D.rule("after", "TooLate", "Survey", {record("Outside")}),
        },
    }
end

local function explore(event, measure)
    local call = a.invoke("Survey", a.arg("sensor"))
    local receipt = C.capture("result", call)
    local steps
    if measure then
        steps = {a.invoke("Remember", C.measure(call, event))}
    else
        steps = {receipt:run(), a.invoke("Remember", receipt:outcomes(event):count())}
    end
    return D.ability("Explore", "sensor:int", steps)
end

local function preview(game)
    for _, item in ipairs(C.describe(game, {occurrences = true})) do
        if item.name == "Survey" then return item.produces end
    end
    error("missing survey")
end

local surface = {"Located", "Mapped"}
local both = {"Located", "Mapped", "Sounded"}
local function verifyEdges(session, computed)
    local edges = session:consequences("Survey")
    local found = {}
    for _, edge in ipairs(edges) do
        assert(edge.instruction > 0)
        local path = edge.owner .. ">" .. edge.target
        found[path] = edge.after or true
    end

    assert(found["Survey>Surface"] and found["Surface>Signal"])
    assert(found["Signal>Located"] == "Recognize")
    assert(found["Survey>Outside"] == "TooLate")
    assert(found["OtherSurvey>Outside"] and found["SeparateChain>Outside"])
    assert(not found["Survey>Trial"] and not found["Survey>Deferred"])
    assert((found["Survey>Underwater"] == true) == computed)
end

local function verify(mode)
    local draft = book(0, mode)
    check.list("fixed preview", preview(draft), surface)
    check.rejects("no public consequence Sounded", C.install, draft, explore("Sounded"))

    local game = C.install(draft, explore("Located"))
    local s = S.open(lib, game)
    local before = s:save()
    verifyEdges(s, false)
    local names = s:produces("Survey")
    check.list("fixed catalog", names, surface)
    names[1] = "Changed"
    check.unchanged("discovery is read only", s, before)

    assert(s:submit(1, "Start", {1}))
    check.equal("captured reaction", s:get(1, "observations"), 1)
    local restored = s:restore(s:save())
    verifyEdges(restored, false)
    check.list("frozen catalog", restored:produces("Survey"), surface)
    if mode ~= "gameplay" then
        local replayed = restored:replay()
        check.unchanged("replay", replayed, s:save())
        check.list("replayed catalog", replayed:produces("Survey"), surface)
    end
end

for _, mode in ipairs({"inspection", "replay", "gameplay"}) do verify(mode) end

local dynamic = book(a.arg("sensor"), "inspection")
check.list("dynamic preview", preview(dynamic), both)
local live = S.open(lib, C.install(dynamic, explore("Sounded", true)))
verifyEdges(live, true)
check.list("dynamic catalog", live:produces("Survey"), both)
assert(live:submit(1, "Start", {0}) and live:get(1, "observations") == 0)
assert(live:submit(1, "Start", {1}) and live:get(1, "observations") == 8)

-- A late transformation can change the actual route after the adapter
-- was generated. Neither the cached preview nor the original book can admit it.
for _, measure in ipairs({false, true}) do
    local game = C.install(book(0, "replay"), explore("Mapped", measure))
    local frozen = S.open(lib, game)
    game.routes[1].definition = "Underwater"

    check.list("original catalog", frozen:fork():produces("Survey"), surface)
    check.list("edited preview", preview(game), {"Sounded"})
    local ok, errors, warnings = S.check(lib, game)
    assert(not ok and #errors == 1 and #warnings == 0)
    local issue = errors[1]
    assert(issue.code == "compile.unavailable_consequence" and issue.constraint == "Mapped")
    assert(issue.action == "Survey" and issue.instruction > 0)
    check.rejects("Survey has no public consequence Mapped", S.open, lib, game)
end

-- The selected compact implementation and public fields are both final
-- admission inputs. Keep the full body available for inspection mode.
local changed = C.install(book(0, "inspection"), explore("Mapped", true))
local function definition(game, name)
    for _, item in ipairs(game.definitions) do
        if item.name == name then return item end
    end
end

local route = definition(changed, "Survey")
route.reduction = D.procedure("Survey", route.params, {a.dispatch("Sensors", 1)})
check.list("ordinary body", S.open(lib, changed):produces("Survey"), surface)

changed.history.mode = "replay"
check.list("selected compact body", preview(changed), {"Sounded"})
check.rejects("Survey has no public consequence Mapped", S.open, lib, changed)

changed.history.mode = "inspection"
definition(changed, "Mapped").context = nil
check.rejects("Survey has no public consequence Mapped", S.open, lib, changed)

local restricted = C.install(book(0, "replay"), explore("Mapped", true))
definition(restricted, "Mapped").context = {{name = "tile", type = "ref", role = "subject"}}
check.rejects("changed public fields on Mapped", S.open, lib, restricted)
