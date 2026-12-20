-- Follow actual standard constructor links in both directions. A populated
-- and an empty zone must stay distinct across writes, restoration and replay.
local Q = require("qntk")
local S = Q.Std
local Source = require("inspector.strata.source")
local Model = require("inspector.terminal.model")
local key = require("inspector.terminal.keys")
local a = S.Author

local function assemble()
    local group, graph = S.Definitions(), S.Catalog()
    local C = group:defineAll({
        shop = Q.Concept(S.Thing) {}:create(),
        item = Q.Concept(S.Thing) {name = S.Parameter.text}:createAll({lamp = {name = "Lamp"}}),
    })
    local zones = group:defineAll({
        rack = Q.Concept(S.Zone) {owner = C.shop, accepts = C.item},
        spare = Q.Concept(S.Zone) {owner = C.shop, accepts = C.item},
    })
    group:declare(graph)

    local store = a.invoke(zones.rack.add, a.ref(1), a.ref(2))
    local setup = {entities = group:creation():finish(), definitions = {S.Command("Store", "", {store})}}
    return graph:compile(S.Compose(setup, group:library()))
end

local spec = assemble()
local session = Q.strata.open(os.getenv("QNTK_STRATA"), spec)
local source = Source.new()
source:attach(session, spec)
local m = Model.new(source, "shop")

local function selectRow(name)
    for i = 1, m.page.count do
        local row = m.page:at(i)
        if row.label == name then
            m:move(i - m.page.index)
            return row
        end
    end
    error("Missing " .. name .. " in " .. m.page.title)
end

local function follow(...)
    for _, name in ipairs({...}) do
        assert(selectRow(name).link)
        m:enter()
    end
end

key(m, string.byte("s"))
assert(m.page.count == 13)
local remaining, notes = {}, {}
for _, scope in ipairs(require("lua.standard.authoring.surface").directory()) do
    for name in pairs(scope.calls) do
        remaining[scope.name .. "." .. name] = true
        assert(type(S[name]) == "function" and S[name] == S[scope.name][name], name)
    end
end

local function walk(page)
    for i = 1, page.count do
        local row = page:at(i)
        local child = page:child(row)
        if row.fold then
            walk(child)
        else
            local key = page.path[2] .. "." .. row.label
            assert(remaining[key], key)
            remaining[key] = nil
            assert(child:at(1).label == "Purpose", key)
            local note = child:at(3)
            assert(note.label == "Authoring" and note.value ~= "", key)
            assert(not notes[note.value], key .. " repeats another call’s authoring note")
            notes[note.value] = key
        end
    end
end

walk(m.page)
assert(next(remaining) == nil)

selectRow("Space")
assert(m:fold(true))
selectRow("Grid")
assert(m:fold(true))
local grid = m.page.index
m:move(1)
assert(m.page:at(m.page.index).label == "Grid")
assert(m:fold(false) and m.page.index == grid)
selectRow("Movement")
assert(m:fold(true))
assert(selectRow("Move").indent == 4)
assert(m:fold(false))
assert(m.page:at(m.page.index).label == "Movement")
assert(m:fold(false))
assert(m:fold(false))
assert(m.page:at(m.page.index).label == "Space")
assert(m:fold(false))
assert(m:fold(true))
assert(selectRow("Movement").fold == "▸")
assert(selectRow("Grid").fold == "▾")

m:jump("Standard")
follow("Costs", "Payment", "Define a price", "PaymentResource")
assert(selectRow("Call").value == "Std.PaymentResource(spec)")

m:jump("Standard")
m:filter("TimingTransfer")
assert(not selectRow("TimingTransfer").guide)
follow("TimingTransfer")
assert(selectRow("Call").value == "Std.TimingTransfer(spec)")

m:jump("Standard")
selectRow("Collections")
assert(m:fold(true))
selectRow("Define membership")
assert(m:fold(true))
follow("DefineZone", "Zone.rack", "Capabilities")
assert(selectRow("Action · add").value == "procedure")
assert(selectRow("Query · contains").value == "query → bool")
follow("entered", "History")
assert(m.page.count == 0)

m:jump("Declarations")
follow("Concept.item", "Models", "lamp")
assert(selectRow("name").value == "Lamp")
m:jump("Declarations")
follow("Concept.item", "Instances", "Object #2", "Declaration", "Native")
assert(m.page.title == "Std.Authoring.Thing")
m:jump("Declarations")
follow("Zone.rack", "Membership")
assert(m.page.count == 0 and session:size() == 0)

assert(session:submit(1, "Store", {}))
for _, current in ipairs({session, session:restore(session:save()):replay()}) do
    source:attach(current, spec)
    m:jump("Declarations")
    follow("Zone.rack", "Membership", "Object #1")
    assert(m.page.count == 1 and m.page:at(1).value:find("Lamp"))
    m:jump("Declarations")
    follow("Zone.spare", "Membership")
    assert(m.page.count == 0)
    m:jump("Declarations")
    follow("Zone.rack", "Capabilities", "entered", "History")
    assert(m.page.count == 1)
end
m:close()
print("Standard capability inspection passed")
