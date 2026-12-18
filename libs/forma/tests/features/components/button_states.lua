-- State painters share geometry, including focus restoration and a press
-- held by multiple independent input streams.
local F = require("forma")
return function()
    love = { graphics = require("tests.support.graphics.canvas")() }
    local ui, state = F.new()
    local Button = F.button { states = { normal = function(_,_,_,s) state = s end } }
    local button = ui:mount(F.bake(Button { id="ok", width=40, height=20 }))
    ui:draw()
    local solves = ui:stats().solves
    local function check(expected)
        ui:draw()
        assert(state == expected and ui:stats().solves == solves, tostring(state))
    end
    check("normal")
    ui:focus(button)
    check("focused")
    button:set("hovered",true)
    check("hovered")
    button:set("selected",true)
    check("selected")
    local a,b = ui:capture("one",button), ui:capture("two",button)
    check("pressed")
    a:release()
    check("pressed")
    b:cancel()
    check("selected")
    button:set("disabled",true)
    check("disabled")
    ui:unmount()
end
