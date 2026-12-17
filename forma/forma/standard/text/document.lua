-- Apply source annotations before wrapping. Each authored occurrence gets
-- a local ordinal that survives reflow, including across a soft line break.
local Document = {}

local function annotate(text, callback)
    local marks = {}
    function marks:apply(first, last, style, options)
        assert(first % 1 == 0 and last % 1 == 0 and first >= 1 and last >= first
            and last <= #text, "invalid annotation range")
        local function boundary(i)
            local b = text:byte(i)
            return not b or b < 128 or b >= 192
        end
        assert(boundary(first) and boundary(last + 1), "annotation splits UTF-8")
        local span = style:extend(options or {}) { text = text:sub(first, last) }
        self[#self + 1] = { first = first, last = last, span = span }
    end
    callback(text, marks)
    table.sort(marks, function(a, b) return a.first < b.first end)
    local cursor, items = 1, {}
    for _, mark in ipairs(marks) do
        assert(cursor <= mark.first, "overlapping annotations")
        if cursor < mark.first then items[#items + 1] = text:sub(cursor, mark.first - 1) end
        items[#items + 1], cursor = mark.span, mark.last + 1
    end
    if cursor <= #text then items[#items + 1] = text:sub(cursor) end
    return items
end

local function inherit(doc, parent, fields)
    local style = {}
    for k, v in pairs(parent) do style[k] = v end
    doc.count = doc.count + 1
    for _, name in ipairs({ "font", "color", "underline", "hover", "action" }) do
        if fields[name] ~= nil then style[name] = fields[name] end
    end
    if fields.hover then style.hover_id = doc.count end
    if fields.action then style.action_id = doc.count end
    if fields.wrap == "none" then style.atomic = true end
    return style
end

local function flatten(doc, model, item, parent)
    if type(item) == "string" then
        doc[#doc + 1] = { text = item, style = parent }
        return
    end
    local fields = model.read(item)
    if fields.items then
        for _, child in ipairs(fields.items) do flatten(doc, model, child, parent) end
        return
    end
    local style = inherit(doc, parent, fields)
    if fields.body then
        local i = #doc.bodies + 1
        doc.bodies[i] = fields.body
        doc[#doc + 1] = { index = i, inline = fields, style = style }
    else
        flatten(doc, model, fields.text, style)
    end
end

function Document.prepare(model, text, callback)
    local doc = { count = 0, bodies = {} }
    if callback then
        assert(type(text) == "string", "annotate expects source prose")
        for _, item in ipairs(annotate(text, callback)) do flatten(doc, model, item, {}) end
    else
        flatten(doc, model, text, {})
    end
    return doc
end

return Document
