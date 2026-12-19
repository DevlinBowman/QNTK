-- Run the local chess game with QNTK's standard LÖVE callbacks.
local qntk = require("qntk")

qntk.run {
    game = require("desktop"),
    screen = require("ui.screen"),
    background = {.066,.14,.145},
}
