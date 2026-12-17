-- Give the command-line verifier a concrete instance of the handbook game.
return require("examples.stones.game") { pile = 5, limit = 2 }
