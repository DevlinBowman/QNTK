-- Realize compatible native objects in a host-supplied context. Quads
-- belong to their image revision and must retire before its last owned pixel.
local Native = {}

local function kindOf(data)
    return data.kind == "sheet" and "image" or data.kind
end

local function identity(data)
    local source = data.source
    if source.native then return source.native end
    local result = { kindOf(data) }
    for _, field in ipairs({ "path", "code", "size", "dpi", "filter_min", "filter_mag", "mode" }) do
        local value = tostring(source[field] or "")
        result[#result + 1] = #value .. ":" .. value
    end
    return table.concat(result, "|")
end

local function create(pool, kind, s)
    if s.native then return s.native end
    local g = pool.graphics
    if kind == "sound" then return pool.audio.newSource(s.path, s.mode or "static") end
    if kind == "shader" then return g.newShader(s.code or s.path) end
    if kind == "image" then return g.newImage(s.path) end
    if s.path then return g.newFont(s.path, s.size, "normal", s.dpi or 1) end
    return g.newFont(s.size, "normal", s.dpi or 1)
end

local function configure(entry, source)
    local object = entry.object
    if entry.kind == "image" then
        if entry.owned then object:setFilter(source.filter_min, source.filter_mag) end
        entry.w, entry.h = object:getDimensions()
        local w, h = entry.w, entry.h
        if object.getPixelDimensions then w, h = object:getPixelDimensions() end
        entry.bytes = w * h * 4
    elseif entry.kind == "font" then
        assert(object.getWidth and object.getHeight, "expected Font")
    elseif entry.kind == "shader" then
        assert(object.send, "expected Shader")
    else
        assert(object.play, "expected Source")
    end
end

local function dispose(object)
    if object.release then object:release() end
end

function Native.obtain(pool, data, cache)
    local key, kind = identity(data), kindOf(data)
    local cached = cache[key]
    if cached then
        assert(cached.kind == kind, "incompatible native asset")
        pool.stats.hits = pool.stats.hits + 1
        return cached
    end
    local object = assert(create(pool, kind, data.source), "asset unavailable")
    local entry = { key = key, kind = kind, object = object, owned = not data.source.native,
        refs = 0, quads = {}, bytes = 0 }
    local ok, reason = pcall(configure, entry, data.source)
    if not ok then
        if entry.owned then dispose(object) end
        error(reason, 0)
    end
    if entry.owned then pool.stats.loads = pool.stats.loads + 1 end
    cache[key] = entry
    return entry
end

local Regions=require("forma.standard.assets.sheets.regions")
function Native.validate(entry,data)
    if data.frames then Regions.validate(data.frames,entry.w,entry.h) end
end

function Native.quad(pool,entry,data,index)
    local f=assert(data.frames,"expected sheet")
    return Native.slice(pool,entry,Regions.index(f,index))
end

function Native.slice(pool,entry,x,y,w,h)
    assert(x>=0 and y>=0 and w>0 and h>0 and x+w<=entry.w and y+h<=entry.h,"invalid image slice")
    local key = table.concat({ x, y, w, h }, "/")
    if not entry.quads[key] then
        entry.quads[key] = pool.graphics.newQuad(x, y, w, h, entry.w, entry.h)
        pool.stats.quads = pool.stats.quads + 1
    end
    return entry.quads[key]
end

function Native.release(pool, entry)
    for _, quad in pairs(entry.quads) do dispose(quad) end
    if entry.owned then
        dispose(entry.object)
        pool.stats.releases = pool.stats.releases + 1
    end
end

return Native
