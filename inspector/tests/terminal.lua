-- Exercise the terminal's real entry, links and keyboard commands from the
-- Chess2 directory with the launcher's Lua path and QNTK_STRATA set.
local source = require("inspector.terminal.runtime")()
local Model = require("inspector.terminal.model")
local View = require("inspector.terminal.view")
local key = require("inspector.terminal.keys")
local B = require("ui.coordinates")
local C = require("chess")
local m = Model.new(source, "chess2")

local function typeKeys(text)
    for i = 1, #text do assert(not key(m, text:byte(i))) end
end

local function field(name)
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
    for _, label in ipairs({...}) do
        local row = field(label)
        assert(row.link and m:child(), label)
        typeKeys("\r")
    end
end

local function render(width, height)
    local lines = {}
    View.draw(m, width, height, function(x, y, text)
        assert(x >= 1 and x <= width and y >= 1 and y <= height)
        lines[y] = (lines[y] or "") .. text
    end)
    return lines
end

local function inspect()
    assert(source.match and not rawget(_G, "love"))
    assert(field("Object #" .. B.id("e2")).value:find("e2"))
    for i = 1, #m.menu do
        m:section(i)
        for j = 1, m.page.count do
            local row = m.page:at(j)
            if row.link and not row.link.edit then assert(m.page:child(row)) end
        end
    end

    typeKeys("oG")
    assert(m.page.index == m.page.count and m.page.index > m.page.capacity)
    local last = m.page:at(m.page.index)
    typeKeys("/" .. last.label .. "\r")
    assert(m.page.count == 1 and m.page:at(1) == last)
    typeKeys("\rh")
    assert(m.page:at(1) == last)
    typeKeys("h")
    assert(m.page.count == m.page.total)

    typeKeys("a")
    assert(m.page.count == 20)
    assert(m:child() and source.session:revision() == 0)
    for _, width in ipairs({40, 54, 80, 106, 150}) do
        assert(render(width, 16)[1]:find("LIVE"))
        typeKeys("?")
        assert(render(width, 16)[3]:find("Browse"))
        typeKeys("?")
    end
    assert(source.session:size() == 0)
end

local function play(from, to)
    typeKeys("a")
    local revision = source.session:revision()
    for i = 1, m.page.count do
        local choice = m.page:at(i).choice
        if choice.data.from == B.id(from) and choice.data.to == B.id(to) then
            m:move(i - 1)
            typeKeys("p")
            assert(source.session:revision() == revision + 1, m.notice)
            assert(not source.match:controls():accepts(choice))
            return
        end
    end
    error("No choice for " .. from .. to)
end

local function capture()
    play("e2", "e4")
    play("d7", "d5")
    play("e4", "d5")
    typeKeys("t")
    follow("Journal")
    assert(m.page.total == source.session:size())
    typeKeys("/finish capture\r")
    assert(m.page.count == 1)
    typeKeys("\r")
    follow("Definition", "declaration")
    assert(field("id").value == C.Capture.id)
    follow("Definition", "History")
    assert(m.page.count == 1)
    typeKeys("r")
    assert(m.confirm)
    typeKeys("\27u")
    assert(source.session:revision() == 2)
    typeKeys("f")
    follow("Capture", "History")
    assert(m.page.count == 0)
    assert(key(m, string.byte("q")))
    m:close()
end

local function declarationColors()
    local focused, other = {}, {}
    View.draw(m, 120, 24, function(_, _, text, role, active)
        local colors = active and focused or other
        if text == "Std.Zone" or text == "deck" or text == "player" then
            colors[text] = role
        end
    end)
    assert(focused.deck == "symbol" and other.deck == "symbol" and other.player == "symbol")
    assert(focused["Std.Zone"] == "accent" and other["Std.Zone"] == "accent")
end

local function foldMethods()
    assert(m.page:at(1).fold == "▸")
    key(m, 261)
    assert(m.page.count == 8 and m.page:at(1).fold == "▾")
    assert(m.page:at(2).label == "Action.deck.add")
    assert(m.page:at(2).link.parent == "Zone.deck")
    typeKeys("j")
    key(m, 260)
    assert(m.page.index == 1)
    key(m, 260)
    assert(m.page.count == 2)
    typeKeys("/deck.add\r")
    assert(m.page.count == 1 and m.page:at(1).label == "Action.deck.add")
    typeKeys("hx")
end

local function draft()
    local Q = require("qntk")
    local S = Q.Std
    local book, definitions = S.Catalog(), S.Definitions()
    local owner = S.Symbol("Concept", "player")
    book:declare(owner)
    local spec
    local ok, errors = Q.strata.check(os.getenv("QNTK_STRATA"), function()
        local deck = Q.Concept(S.Zone) {owner = owner}
        book:declareAll(definitions:defineAll({deck = deck}))
        spec = book:compile(S.Compose({entities = {{id = 1}}}, definitions:library()))
        return spec
    end)
    assert(not ok and spec)
    local Draft = require("inspector.strata.draft")
    m = Model.new(Draft.new(spec, errors), "draft")
    assert(render(120, 20)[1]:find("DRAFT"))
    typeKeys("d")
    assert(m.page:at(1).label == "Zone.deck")
    assert(field("Concept.player").value == "User reference · Unresolved")
    assert(m.page.count == 2)
    assert(field("Zone.deck").value == "User · Std.Zone")
    declarationColors()
    foldMethods()
    follow("Action.deck.add", "Generated by", "contract")
    assert(field("capacity").value == "Native · 65536")
    assert(field("owner").value == "User · player")
    assert(field("entered").value == "Generated · deck.entered")
    follow("add", "Programs", "deck.add.check.capacity")
    assert(field("Purpose").value:find("65536"))
    follow("action", "declaration")
    assert(field("id").value == "Action.deck.add")
    typeKeys("d")
    follow("Zone.deck", "contract", "owner", "Diagnostic")
    assert(field("code").value == "compile.unknown_definition")
    assert(m.page.count < 15)
    follow("Location")
    assert(field("category").value == "catalog")
    typeKeys("h")
    follow("constraint")
    assert(field("name").value == "player")
    assert(key(m, string.byte("r")) and m.reload)
    m:close()
end

local function explicitDefault()
    local Q = require("qntk")
    local S = Q.Std
    local book, definitions = S.Catalog(), S.Definitions()
    local owner = S.Symbol("Concept", "keeper")
    book:declare(owner)
    local entries = {
        first = Q.Concept(S.Zone) {owner = owner, capacity = 65536},
        second = Q.Concept(S.Zone) {owner = owner, capacity = 7},
    }
    book:declareAll(definitions:defineAll(entries))
    local spec = book:compile(S.Compose({entities = {{id = 1}}}, definitions:library()))
    local origins = S.Symbols.origins(spec)
    assert(origins["Zone.first"].supplied.capacity)
    assert(not origins["Zone.first"].supplied.accepts)
    origins["Zone.first"].supplied.capacity = nil
    assert(S.Symbols.origins(spec)["Zone.first"].supplied.capacity)

    local catalog = require("inspector.strata.catalog")(spec)
    assert(catalog.Definitions["second.add.check.capacity"].Purpose:find("fewer than 7 "))
    assert(catalog.Definitions["first.add.check.capacity"].zone == "Zone.first")
end

local function propertyColors()
    local S = require("lua.standard")
    local group, book = S.Definitions(), S.Catalog()
    group:defineAll({tool = S.Concept(S.Thing) {
        charges = S.Parameter.optional(S.Parameter.integer()),
    }})
    group:declare(book)
    local spec = book:compile(S.Compose({entities = {{id = 1}}}, group:library()))
    m = Model.new(require("inspector.strata.draft").new(spec, {}), "properties")
    m:jump("Fields")
    field("tool.charges.present")

    local selected, idle = {}, {}
    View.draw(m, 96, 24, function(_, _, text, role, active)
        local colors = active and selected or idle
        colors[text:match("^%S*")] = role
    end)
    assert(selected.tool == "symbol" and selected.charges == "symbol")
    assert(idle.charges == "symbol" and selected[".present"] == "accent")
    assert(selected["."] == "accent")
    m:close()
end

inspect()
capture()
draft()
require("inspector.tests.standard")
explicitDefault()
propertyColors()
print("Terminal Inspector passed")
