-- Tune each named motion at its declaration. Durations are seconds
-- before speed is applied. The pickup clock runs while the board pauses.
local motion = require("forma.prefabs.motion")
local pixels = require("forma.standard.pixels.motion")
local feel = {
    held={motion.lift {},motion.swing {},motion.bob {},pixels.stabilize},
    fall=motion.fall {
        duration=.24, speed=2, ease=motion.ease.quadIn,
    },
    impact=motion.squashStretch {
        duration=.115, speed=1, pivot={u=.5,v=1},
        amount=.22, stretch=.125, volume=.75,
        compress=.25, pause=.18, extend=.33,
    },
    flight=motion.arc {
        duration=motion.input(function(use) return .34+.028*use.inputs.squares end),
        speed=1,
    },
    landing=motion.bounce {height=6,duration=.10},
    clearance=.95,extraRise=.12,ceiling=.25,
}

feel.miss = motion.rebound {
    clock="pickup",approach=feel.fall,impact=feel.impact,flight=feel.flight,landing=feel.landing,
}
return feel
