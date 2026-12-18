-- Provide a small set of independent assertions shared by the headless
-- acceptance cases and additional contract checks.
local F = require("forma")
local Test = {}

function Test.reject(operation, ...)
    local ok, message = pcall(operation)
    assert(not ok, "expected rejection")
    for _, fragment in ipairs({ ... }) do
        assert(tostring(message):find(fragment, 1, true), tostring(message) .. " lacks " .. fragment)
    end
end

function Test.mount(declaration)
    local ui = F.new()
    return ui, ui:mount(declaration)
end

function Test.draw(ui)
    love.graphics.calls = {}
    ui:draw()
    return love.graphics.calls
end

function Test.meter(ui, width, height, fill, y)
    local calls = Test.draw(ui)
    assert(#calls == 2)
    for i, rect in ipairs(calls) do
        assert(rect.x == 0 and rect.y == (y or 0))
        assert(rect.width == (i == 1 and width or fill) and rect.height == height)
    end
    assert(calls[1].color[2] == 0.15 and calls[2].color[2] == 0.8)
end

return Test
