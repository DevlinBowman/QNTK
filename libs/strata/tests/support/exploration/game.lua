-- Give the command-line verifier a concrete instance of the handbook game.
return dofile("../../examples/strata/stones/game.lua") { pile = 5, limit = 2 }
