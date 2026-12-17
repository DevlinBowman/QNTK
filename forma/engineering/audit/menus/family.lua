-- Try one application-owned family adjustment across independent UI roots.
-- Only subscribed lists need a write. Forma already propagates it to their rows.
local F = require("forma")
local MenuList = require("engineering.audit.menus.list")
local function preferred(source, delta)
    return math.min(source.base + delta, source.limit or math.huge)
end

local Family = {}
Family.__index = Family

function Family.new()
    return setmetatable({ adjustment = 0, linked = {} }, Family)
end

function Family:mount(items, keyOf, layout, options)
    options = options or {}
    local List = MenuList(items, keyOf, layout.list.w, layout.button_gap)
    if options.ink then List = List:extend { ink = options.ink } end
    local ui = F.new()
    local source = { base = layout.button_height, limit = options.limit }
    local root = ui:mount(List { row_height = options.pin or preferred(source, self.adjustment) })
    if not options.pin then self.linked[root] = source end
    return ui, root
end

function Family:adjust(delta)
    assert(type(delta) == "number" and math.abs(delta) < math.huge)
    if self.adjustment == delta then return 0 end
    for root, source in pairs(self.linked) do
        if not root:alive() then self.linked[root] = nil
        else assert(preferred(source, delta) >= 1, "invalid row height") end
    end
    self.adjustment = delta
    local writes = 0
    for root, source in pairs(self.linked) do
        local height = preferred(source, delta)
        if root:property("row_height") ~= height then
            root:set("row_height", height)
            writes = writes + 1
        end
    end
    return writes
end

return Family
