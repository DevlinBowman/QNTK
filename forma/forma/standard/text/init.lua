-- Assemble the typography library entirely from the public authoring API.
-- Applications can specialize these definitions or supply their own painters.
local Content = require("forma.standard.text.content")
local Prepare = require("forma.standard.text.prepare")
local Paint = require("forma.standard.text.paint")

local function one_of(...)
    local allowed = {}
    for _, value in ipairs({ ... }) do allowed[value] = true end
    return function(value) return allowed[value] end
end

local function schema(F, model)
    local function optional(check)
        return function(value) return value == false or check(value) end
    end
    local function contract(name, check, default)
        return F.property { type = name, check = check, default = default }
    end
    F.font = contract("font", optional(function(value)
        return Content.font(value) or model.is_asset(value, "font")
    end), false)
    F.content = F.property { type = "content", check = model.content, accepts = "string", default = "" }
    local seal, read
    seal, read = F.record("color", function(handle, i) return read(handle)[i] end)
    local colors = setmetatable({}, { __mode = "v" })
    local function color(value)
        if not value or read(value) then return value end
        local r, g, b, a = value[1], value[2], value[3], value[4] or 1
        local key = ("%.17g/%.17g/%.17g/%.17g"):format(r, g, b, a)
        if not colors[key] then colors[key] = seal { r, g, b, a } end
        return colors[key]
    end
    F.color = F.property { type = "color", check = optional(Content.color), default = false, normalize = color }
    return {
        text = F.content, font = F.font, color = F.color,
        font_revision = 0, vocabulary_revision = 0,
        annotate = contract("annotator", optional(function(v) return type(v) == "function" end), false),
        fit = contract("fit", optional(model.fonts), false),
        line_gap = F.number { min = 0, default = 0 },
        wrap = contract("wrap", one_of("word", "none"), "word"),
        align = contract("align", one_of("left", "center", "right"), "left"),
        overflow = contract("overflow", one_of("clip", "report", "ellipsis"), "report"),
        hover = "", action = "",
    }
end

return function(F)
    local model = Content.install(F)
    model.is_asset = F.is_asset or function() return false end
    model.seal, model.open = F.record("prepared text")
    model.variant, model.face = F.record("font variant")
    function F.fit_group(spec)
        return require("forma.standard.text.group")(F, model, spec)
    end
    local work = { documents = 0, shapes = 0, flows = 0 }
    function F.text_stats()
        return { documents = work.documents, shapes = work.shapes, flows = work.flows }
    end
    local populate, measure = Prepare(model, work)
    local arrange, draw = Paint.attach(model)
    F.text = F.layout {
        properties = schema(F, model), populate = populate,
        measure = measure, arrange = arrange, draw = draw,
    }
end
