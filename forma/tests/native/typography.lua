-- Compare native font advances, pixels, placement and hit identity on a
-- translated Canvas. Exercise the same public text definitions as the host.
local g = love.graphics

local function wrapped(F, font)
    local width = math.max(font:getWidth("Main"), font:getWidth("Phase")) + 1
    local _, native = font:getWrap("Main Phase", width)
    assert(#native == 2, "expected two native lines")
    local ui = F.new()
    local label = ui:mount(F.bake(F.text {
        font = font, width = width, line_gap = 2,
        text = F.rich { F.span { text = "Main Phase", hover = "phase", color = { 0, 1, 0 } } },
    }))
    local plan = label:measurement()
    assert(#plan.lines == #native and plan.lines[1].width == font:getWidth("Main"))
    ui:draw()
    g.push()
    g.translate(110, 0)
    ui:draw()
    g.pop()
    local key, owner, first = ui:hit(1, 1)
    local _, _, second = ui:hit(1, plan.lines[2].y + 1)
    assert(key == "phase" and owner == label and first.occurrence == second.occurrence)
    assert(ui:stats().bakes == 1 and ui:stats().reuses == 1)
    return ui, plan
end

local function symbol(F, font)
    local Icon = F.visual { width = 6, height = 6, draw = function(c, region)
        g.setColor(1, 0, 0, 1)
        g.rectangle("fill", 0, 0, c.width, c.height)
        region("icon", 0, 0, 6, 6)
    end }
    local ui = F.new()
    local label = ui:mount(F.bake(F.text { font = font, text = F.rich {
        F.inline { body = F.live(Icon {}), width = 12, height = 12, align = "middle" },
        " 25 ", F.span { text = "Aura", color = { 0, 0, 1 } },
    } }))
    g.push()
    g.translate(0, 64)
    ui:draw()
    g.pop()
    local b = label:child(1):bounds()
    assert(b.x == 0 and b.width == 12 and ui:hit(11, b.y + 6) == "icon")
    return ui, b
end

local function pixels(data, plan, b)
    local function count_green(x, row)
        local n = 0
        for i = 0, math.floor(row.width) - 1 do
            for j = 0, math.floor(row.height) - 1 do
                local r, green, blue, a = data:getPixel(x + i, 3 + row.y + j)
                if green > 0.5 and r < 0.05 and blue < 0.05 and a > 0.5 then n = n + 1 end
            end
        end
        return n
    end
    for _, row in ipairs(plan.lines) do
        local count = count_green(5, row)
        assert(count > 0 and count_green(115, row) == count, "baked glyph mismatch")
    end
    local red, green = data:getPixel(11, math.floor(73 + b.y))
    assert(red > 0.99 and green < 0.01, "inline pixel")
end

return function(F, host)
    local font = g.newFont(16)
    local canvas = g.newCanvas(240, 110, { dpiscale = 1 })
    g.setCanvas(canvas)
    g.clear(0, 0, 0, 0)
    g.origin()
    g.translate(5, 3)
    g.setColor(1, 0.5, 0, 1)
    local previous, depth = g.getFont(), g.getStackDepth()
    local words, plan = wrapped(F, font)
    local icons, b = symbol(F, font)
    host(canvas)
    assert(g.getFont() == previous and g.getStackDepth() == depth, "font or stack leaked")
    g.setCanvas()
    pixels(canvas:newImageData(), plan, b)
    words:release_bakes()
    icons:release_bakes()
    assert(font:getWidth("Main") > 0, "borrowed font released")
    canvas:release()
end
