-- Describe native sources without opening files. A sheet and its clips
-- share one validated mapping between logical frames and atlas coordinates.
local Catalog = {}
local Regions=require("forma.standard.assets.sheets.regions")

local function integer(n)
    return type(n) == "number" and n > 0 and n % 1 == 0
end

local function copy(input)
    local out = {}
    for k, v in pairs(input) do out[k] = v end
    return out
end

local function frames(input)
    local f = copy(input)
    assert(integer(f.count) and integer(f.width) and integer(f.height), "invalid frame dimensions or count")
    f.columns = f.columns or f.count
    assert(integer(f.columns), "invalid columns")
    f.rows = f.rows or math.ceil(f.count / f.columns)
    assert(integer(f.rows) and f.rows * f.columns >= f.count, "invalid rows")
    f.spacing_x, f.spacing_y = f.spacing_x or 0, f.spacing_y or 0
    assert(integer(f.spacing_x + 1) and integer(f.spacing_y + 1), "invalid frame spacing")
    f.direction = f.direction or "forward"
    assert(f.direction == "forward" or f.direction == "pingpong", "unsupported direction")
    if f.duration then assert(f.duration > 0 and f.duration < math.huge, "invalid frame duration") end
    if f.regions then f.regions=Regions.copy(f) end
    local supported = { regions=true, width = true, height = true, count = true, rows = true, columns = true,
        duration = true, direction = true, spacing_x = true, spacing_y = true }
    for key in pairs(f) do assert(supported[key], "unsupported frame field " .. tostring(key)) end
    return f
end

local function source(kind, spec)
    local data = copy(spec)
    if data.native then
        assert(not data.path and not data.code, "borrowed asset cannot specify another source")
    elseif kind == "font" then
        assert(integer(data.size), "expected font size")
    elseif kind == "shader" and data.code then
        assert(type(data.code) == "string" and not data.path, "expected shader source")
    else
        assert(type(data.path) == "string" and data.path ~= "", "expected asset path")
    end
    if kind == "image" then
        local filter = data.pixel and "nearest" or "linear"
        data.filter_min = data.filter_min or filter
        data.filter_mag = data.filter_mag or filter
    end
    return data
end

local clip=require("forma.standard.assets.sheets.sequence")

local function catalog(name, wrap, read)
    local entries, methods = {}, {}
    local function add(kind, key, spec)
        assert(type(key) == "string" and key ~= "" and not entries[key], "invalid or duplicate asset name")
        local image = kind == "sheet" and assert(spec.image, "missing sheet image") or spec
        local base = read(image)
        assert(not base or kind == "sheet" and base.kind == "image", "expected image source")
        local data = { name = name .. "." .. key, kind = kind,
            source = base and base.source or source(kind == "sheet" and "image" or kind, image) }
        if kind == "sheet" then data.frames = frames(spec.frames) end
        if spec.fallback then
            local fallback = read(spec.fallback)
            assert(fallback and Catalog.compatible(data, fallback), "incompatible asset fallback")
            data.fallback = fallback
        end
        entries[key] = wrap(data)
        return entries[key]
    end
    for _, kind in ipairs({ "image", "sheet", "shader", "font", "sound" }) do
        methods[kind] = function(_, key, spec) return add(kind, key, spec) end
    end
    function methods:export(items)
        local exports = copy(items or entries)
        for _, item in pairs(exports) do assert(read(item), "expected an asset export") end
        return setmetatable({}, { __index = exports, __newindex = function() error("immutable exports") end })
    end
    return methods
end

function Catalog.compatible(a, b)
    if a.kind ~= b.kind then return false end
    if not a.frames then return true end
    local x, y = a.frames, b.frames
    if x.count~=y.count or x.direction~=y.direction then return false end
    for i=1,x.count do
        if Regions.duration(x,i)~=Regions.duration(y,i) then return false end
    end
    return true
end

function Catalog.install(F)
    F.aseprite=require("forma.standard.assets.sheets.aseprite")
    local methods = {}
    local wrap, read = F.record("Forma asset", methods)
    function F.assets(input)
        assert(type(input.name) == "string" and input.name ~= "", "expected asset catalog name")
        return catalog(input.name, wrap, read)
    end
    function F.is_asset(value, kind)
        local data = read(value)
        return data ~= nil and (not kind or data.kind == kind)
    end
    function methods:describe()
        local d = read(self)
        return { name = d.name, kind = d.kind, source = copy(d.source), frames = d.frames and frames(d.frames) }
    end
    function methods:clip(options)
        return clip(F, assert(read(self).frames, "expected sheet"), options or {})
    end
    return read
end

return Catalog
