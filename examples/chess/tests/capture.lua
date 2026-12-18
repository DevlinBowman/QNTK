-- Follow each committed capture through Strata and the participant's
-- history. A failed move, a transfer and an undo must leave no victim.
local B = require("rules.board")
local id = B.id
local Chess = require("chess")

local function verify(session,victim,square)
    local fact = assert(session:latest(Chess.Capture.publish.name))
    local app = session:occurrence(session:packet_of(fact.event)).application
    assert(app.owner==Chess.Transfer.id and app.definition==Chess.Capture.id)
    assert(fact.inputs.victim==id(victim) and fact.inputs.square==id(square))
    assert(session:get(1,"quiet")==0)
end

local function check(game,from,to,square,attacker,victim,piece,step)
    local s = game.session
    local events = s:events("Captured")
    assert(#events==1 and #game.view.captures==1)
    local hit = s:occurrence(events[1])
    local p,row = hit.inputs,game.view.captures[1]
    assert(p.source==id(from) and p.target==id(to) and p.square==id(square))
    assert(p.attacker==id(attacker) and p.victim==id(victim) and p.victimKind==piece and p.victimSide==2)
    assert(row.from==p.source and row.to==p.target and row.square==p.square)
    assert(row.attacker==p.attacker and row.victim==p.victim and row.victimKind==piece and row.victimSide==2)
    assert(row.evidence.revision==hit.revision and row.evidence.occurrence)
    local moved = s:latest("Moved")
    assert(moved.revision==hit.revision and moved.inputs.unit==p.attacker and moved.inputs.step==p.step)
    if step then assert(s:occurrence(p.step).name==step) else assert(p.step==0) end
    verify(s,victim,square)
    verify(s:restore(s:save()),victim,square)
    local replay = s:replay()
    verify(replay,victim,square)
    assert(replay:save()==s:save())
    assert(game:undo() and #game.view.captures==0 and #game.session:events("Captured")==0)
    game:close()
end

return function(open,play)
    local game = open()
    play(game,"e2e4")
    play(game,"d7d5")
    assert(#game.view.captures==0)
    play(game,"e4d5")
    check(game,"e4","d5","d5","e2","d7",B.pawn,"PawnStep")
    game = open()
    for _,move in ipairs({"e2e4","a7a6","e4e5","d7d5","e5d6"}) do play(game,move) end
    check(game,"e5","d6","d5","e2","d7",B.pawn,"PawnStep")
    game = open("7k/8/8/8/8/2b5/8/1N2K3 w - - 17 1")
    play(game,"b1c3")
    check(game,"b1","c3","c3","b1","c3",B.bishop)
    game = open("1r5k/P7/8/8/8/8/8/4K3 w - - 0 1")
    play(game,"a7b8",B.queen)
    check(game,"a7","b8","b8","a7","b8",B.rook,"PawnStep")
    game = open("k3r3/8/8/8/8/3n4/4P3/4K3 w - - 0 1")
    assert(not game.session:submit(1,"Move",{id("e2"),id("d3"),0}))
    assert(#game.session:events("Captured")==0)
    game:close()
end
