-- Exercise the public API with other vocabulary, malformed declarations and
-- nested bindings. These checks should work with no LÖVE globals at all.
local F = require("forma")
local reject = require("tests.support.assertions").reject

local function scalar_defaults()
    local fields = { label = "first", active = true, amount = 4 }
    local Visual = F.visual { properties = fields, draw = function() end }
    fields.label = "changed"
    local declaration = Visual { active = false }
    local instance = F.new():mount(declaration)
    assert(instance:property("active") == false and instance:property("label") == "first")
    instance:set("amount", 0)
    assert(instance:property("amount") == 0)
    reject(function() declaration.active = true end, "read-only")
    reject(function() Visual.amount = 2 end, "read-only")
    reject(function() instance:set("active", 1) end, "root.active", "boolean")
    reject(function() instance:set("height", -1) end, "root.height")
    reject(function() instance:set("amount", 0/0) end, "finite")
end

local function nested_bindings()
    local Shell = F.component {
        properties = { progress = F.number { default = 0, min = 0, max = 1 } },
        body = F.part("inner", F.meter { value = F.props.progress }),
    }
    local ui = F.new()
    local outer = ui:mount(Shell {})
    local inner = outer:part("inner")
    outer:set("progress", 0.625)
    local info = inner:part("bar"):explain("value")
    assert(info.value == 0.625 and info.parent.parent.path == "root.progress")
    reject(function() inner:set("value", 1) end, "bound", "root.progress")
    reject(function() ui:mount(F.meter { width = F.props.missing }) end, "root.width", "missing")
    assert(inner:property("value") == 0.625)
end

local function reject_bad_bindings()
    local Narrow = F.visual {
        properties = { value = F.number { default = 0, min = 0, max = 0.5 } },
        draw = function() end,
    }
    reject(function() F.meter:extend { parts = { bar = F.replace(Narrow) } } end,
        "parts.bar.value", "full range")
    reject(function() F.meter:extend { parts = { bar = { value = F.props.absent } } } end,
        "parts.bar.value", "absent")
    reject(function() F.meter:extend { parts = { wrong = {} } } end, "parts.wrong")
    reject(function() F.number { default = 1, min = 3, max = 2 } end, "min")
    reject(function() F.meter:extend { parts = { bar = { height = false } } } end, "parts.bar.height")
    reject(function() F.visual { properties = false, draw = function() end } end, "visual.properties")
    reject(function() F.meter { parts = F.replace(Narrow) } end, "component.parts")
end

local function replace_specialized_visual()
    local Source = F.visual { properties = { phase = 0, tint = "blue" }, draw = function() end }
    local Bound = Source:extend { phase = F.props.progress, tint = "green" }
    local Example = F.component {
        properties = { progress = 0.5 },
        body = F.part("display", Bound {}),
    }
    local Swap = Example:extend { parts = { display = F.replace(Source) } }
    local instance = F.new():mount(Swap {})
    local display = instance:part("display")
    assert(display:property("tint") == "blue" and display:property("phase") == 0.5)
    instance:set("progress", 0.75)
    assert(display:property("phase") == 0.75)
end

return function()
    scalar_defaults()
    nested_bindings()
    reject_bad_bindings()
    replace_specialized_visual()
    print("additional contracts: scalars, nested bindings, rejection and inherited bindings passed")
end
