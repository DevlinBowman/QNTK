-- Exercise compatible sharing, scoped artwork, invalid imports, live
-- replacement, native ownership and retirement with independent clients.
local F = require("forma")
local T = require("tests.support.assertions")
local graphics = require("tests.support.graphics.surfaces")
local profile = {
    sprite = { path = "fixture-strip", filter_min = "nearest", filter_mag = "nearest" },
    frames = { width = 48, height = 48, count = 9, duration = 0.25 },
}

local function shared(api)
    local g, assets = graphics(), F.assets { name = "cards" }
    local rope = assets:sheet("rope", { image = profile.sprite, frames = profile.frames })
    local art = assets:export { Rope = rope }
    local r = F.resources { graphics = g }
    local first, second = F.new { resources = r }, F.new { resources = r }
    local card = F.bake(api.sprite { source = art.Rope })
    local a, b = first:mount(card), second:mount(card)
    assert(#g.images == 0)
    first:draw()
    second:draw()
    assert(#g.images == 1 and #g.regions == 1 and g.images[1].min == "nearest")
    assert(a:bounds().width == 48 and r:stats().borrows == 2)
    local p = F.player(first)
    local run = p:play(rope:clip { loop = true } { target = a }, { owner = a })
    p:advance(profile.frames.duration)
    first:draw()
    assert(b:property("frame") == 1 and #g.regions == 2 and g.regions[2].x == 48)
    first:unmount()
    assert(run:status() == "cancelled" and #g.freed == 0)
    b:set("frame", 2)
    second:draw()
    assert(#g.regions == 2 and r:stats().borrows == 1)
    second:unmount()
    assert(#g.freed == 3 and g.freed[3] == g.images[1] and r:stats().bytes == 0)
end

local function overrides(api)
    local g, assets = graphics(), F.assets { name = "icons" }
    local function sheet(name, path, frames)
        return assets:sheet(name, { image = { path = path }, frames = frames or profile.frames })
    end
    local base, other = sheet("base", "day"), sheet("other", "night")
    local big = sheet("big", "large", { width = 96, height = 96, count = 9, duration = 0.25 })
    local r = F.resources { graphics = g }
    local sub = r:scope { [base] = other }
    local ui, dark = F.new { resources = r }, F.new { resources = sub }
    local sprite = F.bake(api.sprite { source = base })
    local a, b = ui:mount(sprite), dark:mount(sprite)
    ui:draw()
    dark:draw()
    assert(sub:explain(base).source == "icons.other" and r:explain(base).source == "icons.base")
    assert(sub:explain(base).consumers == 1 and r:explain(base).consumers == 1)
    local before, sibling = ui:stats(), dark:stats()
    assert(r:replace(base, other, 1) == 2 and #g.images == 2)
    ui:draw()
    assert(ui:stats().solves == before.solves and ui:stats().bakes == before.bakes + 1)
    T.reject(function() r:replace(base, big, 1) end, "stale")
    T.reject(function() r:replace(base, sheet("bad", "tiny")) end, "atlas bounds")
    T.reject(function() r:replace(base, sheet("absent", "missing")) end, "unavailable")
    assert(r:revision(base) == 2 and a:bounds().width == 48 and g.images[3].released)
    r:replace(base, big, 2)
    ui:draw()
    dark:draw()
    assert(a:bounds().width == 96 and b:bounds().width == 48 and dark:stats().bakes == sibling.bakes)
    assert(ui:stats().solves == before.solves + 1)
    r:reset()
    ui:draw()
    dark:draw()
    assert(ui:stats().bakes == before.bakes + 3 and dark:stats().bakes == sibling.bakes + 1)
    ui:unmount()
    dark:unmount()
    assert(r:stats().entries == 0)
end

local function ownership()
    local g, assets = graphics(), F.assets { name = "host" }
    local r = F.resources { graphics = g, budget = 432 * 48 * 4 }
    local image = assets:image("A", { path = "icon" })
    local borrowed = g.newImage("native")
    local host = assets:image("B", { native = borrowed })
    local optional = assets:image("optional", { path = "missing", fallback = image })
    local nearest = assets:image("pixel", { path = "icon", filter_min = "nearest" })
    local a, b, c = r:borrow(image), r:borrow(optional), r:borrow(nearest)
    assert(a:get() == b:get() and a:get() ~= c:get() and r:stats().fallbacks == 1)
    assert(a:get().min == "linear" and c:get().min == "nearest")
    assert(b:release() and not b:release() and a:release() and c:release())
    assert(r:stats().entries == 1)
    r:trim()
    local ui = F.new { resources = r }
    local live = ui:mount(F.bake(F.image { source = host }))
    ui:draw()
    live:set("source", image)
    ui:draw()
    assert(r:stats().borrows == 1 and not borrowed.released and not borrowed.min)
    ui:unmount()
    r:trim()
    assert(r:stats().entries == 0 and not borrowed.released)
end

local function fonts()
    local g, assets = graphics(), F.assets { name = "fonts" }
    local r = F.resources { graphics = g }
    local small, big = assets:font("small", { size = 12 }), assets:font("large", { size = 24 })
    local ui = F.new { resources = r }
    local title = F.bake(F.text { font = small, text = "Title" })
    local row = ui:mount(F.row { title, title })
    ui:draw()
    local w, n = row:bounds().width, ui:stats().measures
    assert(r:stats().loads == 1)
    row:child(1):set("color", { 1, 0, 0, 1 })
    ui:draw()
    assert(ui:stats().measures == n)
    r:replace(small, big)
    ui:draw()
    assert(row:bounds().width == w * 2 and r:stats().loads == 2)
    ui:unmount()
    assert(r:stats().releases == 2)
end

return function(api)
    shared(api)
    overrides(api)
    ownership()
    fonts()
end
