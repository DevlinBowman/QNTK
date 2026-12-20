-- Run the local chess game with QNTK's standard LÖVE callbacks.
local qntk = require("qntk")

qntk.run {
    game = require("desktop"),
    screen = function(controls) return require("ui.screen")(controls) end,
    background = {.066,.14,.145},
}
