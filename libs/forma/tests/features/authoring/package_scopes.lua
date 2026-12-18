-- Exercise cross-screen edits, local pins, late mounts, rollback and retirement
-- using only public definitions and the same package reference in every tree.
local F = require("forma")
local Menu = F.package { name = "menu", defaults = {
    height = F.number { min = 1, default = 52 }, gap = F.number { min = 0, default = 4 }, label = "Title",
} }
local M = Menu.values
local Row = F.visual {
    properties = { label = "", limit = 90 },
    measure = function(m)
        assert(m.height <= m.props.limit, "row too tall")
        return 20, m.height
    end,
    draw = function(c) assert(c.label) end,
}
Menu:export { Row = Row:extend { height = M.height, label = M.label }, List = F.column:extend { gap = M.gap } }

local function mount(scope, limit)
    local ui = F.new { scope = scope }
    local root = ui:mount(Menu.List { F.key("a", Menu.Row { limit = limit }), F.key("b", Menu.Row { height = 52 }) })
    ui:draw()
    return ui, root
end

return function()
    love = { graphics = require("tests.support.graphics.recorder")() }
    local root = F.scope { packages = { Menu } }
    local localScope = root:extend { [Menu] = { label = "Local" } }
    local a, list = mount(root, 80)
    local b, other = mount(localScope, 60)
    local item = list:item("a")
    a:focus(item)
    assert(root:update { [Menu] = { height = 54, gap = 5 } } == 4)
    assert(a:focused() == item and item:property("height") == 54 and list:item("b"):property("height") == 52)
    assert(other:item("a"):property("height") == 54 and item:explain("height").reference == "menu.height")
    local solves = a:stats().solves
    assert(root:update { [Menu] = { label = "Global" } } == 2)
    a:draw()
    assert(a:stats().solves == solves and other:item("a"):property("label") == "Local")
    assert(not pcall(root.update, root, { [Menu] = { height = 70, label = "bad" } }))
    assert(item:property("height") == 54 and item:property("label") == "Global")
    assert(not pcall(root.update, root, { [Menu] = { gap = -1 } }))
    assert(not pcall(function() return Row { height = M.label } end))
    localScope:update { [Menu] = { height = 54 } }
    item:set("height", 54)
    local sources = {}
    for _, field in ipairs(root:impact(M.height)) do sources[field.source] = true end
    assert(sources.instance and sources.override and #localScope:impact(M.height) == 1)
    assert(root:update { [Menu] = { height = 59 } } == 0)
    assert(localScope:inherit(M.height) == 1 and other:item("a"):property("height") == 59)
    local c, late = mount(root, 60)
    assert(late:item("a"):property("height") == 59 and item:property("height") == 54)
    for i = 1, 120 do a:draw() end
    assert(a:stats().solves == solves)
    a:unmount()
    b:unmount()
    c:unmount()
    assert(root:update { [Menu] = { height = 60, label = "done" } } == 0)
end
