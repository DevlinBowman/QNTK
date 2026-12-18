-- Give a promoting pawn two legal advances to the same destination.
-- Selecting a movement narrows the available promotions without committing it.
local Q = require("qntk")
package.path = package.path..";examples/chess/?.lua"
local Chess = require("chess")
local B = require("rules.board")
require("pieces.standard")(Chess,function(name,spec)
    if name=="Pawn" then
        spec.chooseMovement = true
        spec.movement = {
            Chess.Move.Advance {offset={0,1}},
            Chess.Move.Advance {direction=Chess.forward,distance=1},
            Chess.Move.Advance {offset={0,2},requires=Chess.OnStartingRank},
        }
    end
end)
local game = require("game")
game.save = {name="promote",format="independent-v1"}
local Keys = require("ui.keys")
local Input = require("ui.input")
local function exercise(position,source,target,step,replacement)
    local options = {library=arg[1],initial=position,backend=Q.memoria.memory()}
    local match = assert(Q.match(game,options))
    local from,to = B.id(source),B.id(target)
    local input = Input.new(match:controls())
    local before = match.session:save()
    assert(not match.session:submit(match.seat,"Move",{from,to,3,replacement}))
    assert(not match.session:submit(match.seat,"Move",{from,to,step,B.king}))
    assert(input:activate(Keys.square(from)) and input:activate(Keys.square(to)))
    assert(#input.move.order==2 and input.move.targets[to].count==8)
    assert(not input:activate(Keys.promotion(3)))
    assert(input:activate(Keys.promotion(step)) and #input.move.order==4)
    input:point(Keys.promotion(replacement))
    assert(input.preview.movement=="Advance "..step and input.preview.promotion==replacement)
    assert(match.session:save()==before)
    local ok,_,receipt = input:activate(Keys.promotion(replacement))
    local move = receipt.evidence.moves[1]
    assert(ok and move.option==step and move.site=="movement."..step and move.promotion==replacement)
    assert(match.session:replay():get(to,"kind")==replacement)
    match:close()
    match = assert(Q.match(game,options))
    assert(match.view.moves[1].option==step and match.view.moves[1].promotion==replacement)
    match:close()
end
exercise("7k/P7/8/8/8/8/8/7K w - - 0 1","a7","a8",1,B.rook)
exercise("7k/8/8/8/8/8/p7/7K b - - 0 1","a2","a1",2,B.knight)
print("Independent movement and promotion passed on both sides")
