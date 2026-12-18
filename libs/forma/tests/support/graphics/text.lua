-- Record font calls separately from Forma's work counters. This deterministic
-- stand-in models variable point sizes and one kerning pair without a window.
local Fixture = {}

function Fixture.font(size, width)
    local font = { calls = 0, w = width or size / 2, h = size }
    function font:getWidth(text)
        self.calls = self.calls + 1
        local _, count = text:gsub("[^\128-\191]", "")
        local _, kern = text:gsub("AV", "")
        return count * self.w - kern
    end
    function font:getHeight()
        self.calls = self.calls + 1
        return self.h
    end
    function font:getBaseline()
        self.calls = self.calls + 1
        return self.h - 2
    end
    return font
end

function Fixture.graphics()
    local g = require("tests.support.graphics.canvas")()
    local font
    function g.setFont(f) font = f end
    g.count, g.printed = 0, {}
    function g.print(content, x, y)
        g.count = g.count + 1
        if g.collect == false then return end
        local words = {}
        if type(content) == "table" then
            for i = 2, #content, 2 do words[#words + 1] = content[i] end
        else
            words[1] = content
        end
        local left, top = g.transformPoint(x, y)
        g.printed[g.count] = { text = table.concat(words), raw = content,
            x = left, y = top, font = font, color = { g.getColor() } }
    end
    function g.intersectScissor(x, y, w, h)
        g.clip = { x, y, w, h }
    end
    love.graphics = g
    return g
end

return Fixture
