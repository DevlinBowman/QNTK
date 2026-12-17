-- Build immutable text descriptions with ordinary Lua factories. Only
-- embedded declarations acquire visits, even for deeply nested spans.
local Content = {}

local function copy(base, fields, schema)
    local out = {}
    for k, v in pairs(base) do out[k] = v end
    assert(type(fields) == "table" and not getmetatable(fields), "expected fields")
    for k, v in pairs(fields) do
        assert(schema[k] and schema[k](v), "invalid inline field " .. tostring(k))
        if k == "color" then v = { v[1], v[2], v[3], v[4] or 1 } end
        out[k] = v
    end
    return out
end

local function factory(F, label, schema, publish)
    local methods, define, read = {}
    local function declare(self, fields)
        local values = copy(read(self), fields, schema)
        return publish(values)
    end
    define, read = F.record(label, methods, declare)
    function methods:describe()
        return copy({}, read(self), schema)
    end
    function methods:extend(fields)
        return define(copy(read(self), fields, schema))
    end
    return define({})
end

local function array(items)
    assert(type(items) == "table" and not getmetatable(items), "expected an array")
    local n = 0
    for i in pairs(items) do
        assert(type(i) == "number" and i >= 1 and i % 1 == 0, "invalid ordinal")
        n = n + 1
    end
    assert(#items == n, "sparse array")
    return n
end

function Content.font(v)
    if type(v) == "userdata" then return v.typeOf and v:typeOf("Font") end
    return type(v) == "table" and type(v.getWidth) == "function" and type(v.getHeight) == "function"
end

function Content.color(v)
    if type(v) ~= "table" then return false end
    for i = 1, 4 do
        if i == 4 and v[i] == nil then break end
        if type(v[i]) ~= "number" or v[i] ~= v[i] or math.abs(v[i]) == math.huge then return false end
    end
    return true
end

local function key(v) return type(v) == "string" and v ~= "" end
local function number(v) return type(v) == "number" and math.abs(v) < math.huge end

local function inline(F, model)
    local em, units = F.record("em")
    function F.em(n)
        assert(number(n) and n > 0, "expected positive em size")
        return em(n)
    end
    function model.extent(value, height, fallback)
        if units(value) then return units(value) * height end
        return value or fallback
    end
    local function dimension(v) return units(v) or number(v) and v > 0 end
    local rules = {
        align = function(v) return v == "baseline" or v == "middle" end,
        body = function(v) return type(v) == "table" and v.describe end,
        offset_y = number, width = dimension, height = dimension, hover = key, action = key,
    }
    F.inline = factory(F, "inline", rules, function(fields)
        assert(fields.body, "inline requires body")
        return model.item(fields)
    end)
end

local function items(F, model)
    local methods = {}
    model.item, model.read = F.record("text item", methods)
    function methods:describe()
        local fields, out = model.read(self), {}
        for k, value in pairs(fields) do
            if k == "color" or k == "items" then
                out[k] = {}
                for i, item in ipairs(value) do out[k][i] = item end
            else
                out[k] = value
            end
        end
        return out
    end
    function methods:extend(fields)
        local base = model.read(self)
        assert(not base.items, "extend a span or inline definition")
        local kind = base.body and F.inline or F.span
        return kind:extend(base):extend(fields)
    end
end

function Content.install(F)
    local model = {}
    items(F, model)
    local fit, fonts = F.record("fit")
    model.fonts = fonts
    function F.fit(options)
        local list = {}
        for i = 1, array(options.fonts) do
            local font = options.fonts[i]
            assert(Content.font(font), "invalid candidate font")
            list[i] = font
        end
        assert(#list > 0, "expected candidate fonts")
        assert(not options.overflow or options.overflow == "report", "fit expects report overflow")
        return fit(list)
    end
    function model.content(v) return type(v) == "string" or model.read(v) ~= nil end
    function F.rich(items)
        local list = {}
        for i = 1, array(items) do
            assert(model.content(items[i]), "invalid text item " .. i)
            list[i] = items[i]
        end
        return model.item({ items = list })
    end
    local schema = {
        text = model.content, font = Content.font, color = Content.color, hover = key, action = key,
        underline = function(v) return type(v) == "boolean" end,
        wrap = function(v) return v == "none" or v == "word" end,
    }
    F.span = factory(F, "span", schema, function(fields)
        assert(fields.text, "span requires text")
        return model.item(fields)
    end)
    inline(F, model)
    return model
end

return Content
