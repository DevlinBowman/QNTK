-- Retain annotations, native advances and fitted plans independently.
-- Child identities and paint colors never enter a shared geometry result.
local Cache = require("forma.standard.text.cache")
local Document = require("forma.standard.text.layout.document")
local Metrics = require("forma.standard.text.layout.metrics")
local Lines = require("forma.standard.text.layout.lines")
local Placement = require("forma.standard.text.layout.placement")

local function sizes(m, doc)
    assert(m.count == #doc.bodies, "changed embedded population requires a new mount")
    local result, signature = {}, {}
    for i, body in ipairs(doc.bodies) do
        assert(m:declaration(i) == body, "changed embedded declaration requires a new mount")
        local w, h = m:measure(i)
        assert(w > 0 and h > 0, "inline requires positive intrinsic dimensions")
        result[i] = { w, h }
        signature[i] = ("%.17g,%.17g"):format(w, h)
    end
    return result, table.concat(signature, "/")
end

local function candidates(model, props, variant)
    if variant then
        local selected = assert(model.face(variant), "expected a font variant")
        return { selected }
    end
    if props.fit then return model.fonts(props.fit) end
    assert(props.font, "text requires a font or fit candidates")
    return { props.font }
end

local function options(m)
    local p = m.props
    return { width = m.max_width, height = m.max_height, fixed = m.width,
        gap = p.line_gap, wrap = p.wrap, align = p.align, overflow = p.overflow }
end

local function choose(model, shapes, fonts, doc, dims, opts, revision)
    local rows, index, shaped
    for i, font in ipairs(fonts) do
        shaped = shapes(doc, font, revision)
        rows, index = Lines.measure(model, shaped, dims, opts), i
        if rows.w <= opts.width and rows.h <= opts.height then break end
    end
    if opts.overflow == "ellipsis" and rows.w > opts.width then
        opts.ellipsis = true
        rows = Lines.measure(model, shaped, dims, opts)
    end
    local width = opts.fixed or math.min(opts.width, rows.w)
    local data, lines = Placement.build(rows, width, opts.align)
    local report = { lines = lines, candidate = index,
        fragments = data.targets, icons = data.icons,
        width = rows.w, height = rows.h, shortened = rows.shortened or false,
        overflow = rows.w > opts.width or rows.h > opts.height }
    return { width = rows.w, height = rows.h, handle = model.seal(data, report) }
end

local function memo(limit, compute, work, key)
    local lookup, save = Cache.new(limit)
    return function(...)
        local cached = lookup(...)
        if cached then return cached end
        work[key] = work[key] + 1
        return save(compute(...), ...)
    end
end

return function(model, work)
    local function prepare(text, callback) return Document.prepare(model, text, callback) end
    local document = memo(256, prepare, work, "documents")
    local shape = memo(256, Metrics.shape, work, "shapes")
    local lookup, save = Cache.new(256)
    local function source(p)
        return document(p.text, p.annotate, p.vocabulary_revision)
    end
    local function populate(props)
        if type(props.text) == "string" then return {} end
        return source(props).bodies
    end
    local function measure(m)
        local doc = source(m.props)
        local dims, signature = sizes(m, doc)
        local o, revision = options(m), m.props.font_revision
        local fonts = candidates(model, m.props, m.variant)
        if model.is_asset(fonts[1], "font") then fonts = { m:resource(fonts[1]):get() } end
        local family = m.variant or m.props.fit or fonts[1]
        local plan = lookup(doc, signature, family, revision, o.width, o.height,
            o.fixed, o.gap, o.wrap, o.align, o.overflow)
        if not plan then
            work.flows = work.flows + 1
            plan = choose(model, shape, fonts, doc, dims, o, revision)
            save(plan, doc, signature, family, revision, o.width, o.height,
                o.fixed, o.gap, o.wrap, o.align, o.overflow)
        end
        return plan.width, plan.height, plan.handle
    end
    return populate, measure
end
