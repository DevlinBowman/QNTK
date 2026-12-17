-- Exercise identical-looking actions across distinct publications, input
-- owners and bindings. Focus cannot authorize a retired decision.
local B = require("rules.board")

local function publication(qntk,open)
    local game = open()
    local controls = game:controls()
    local move = qntk.selection(controls,{source="from",target="to",choice="promotion"})
    local from,to = B.id("e2"),B.id("e4")
    local initial = controls.decision
    assert(move:activate(from))
    local preview = assert(move:point(to))
    local row = preview.row
    assert(move.targets[to].direct==row and preview==move:point(to))
    local other = assert(move.sources[B.id("d2")].targets[B.id("d4")].direct)
    row.data,other.data = other.data,row.data
    local changed = qntk.selection(controls,{source="from",target="to",choice="promotion"})
    assert(changed:activate(B.id("d2")))
    assert(not changed:point(B.id("d4")) and not changed:activate(B.id("d4")))
    row.data,other.data = other.data,row.data
    assert(controls.decision==initial and controls.view.turn==1)
    local original = row.route
    row.route = game.routes[1].route
    if row.route==original then row.route = game.routes[2].route end
    assert(not controls:play(row) and not controls:preview(row))
    row.route = original
    assert(controls.decision==initial)
    local ok,why,receipt = move:activate(to)
    assert(ok and not why and #receipt.evidence.moves==1)
    local actual = receipt.evidence.moves[1]
    assert(actual.from==from and actual.to==to and actual.site=="movement.2")
    assert(actual.evidence.revision==receipt.revision and not actual.step)
    assert(game:undo() and controls.decision~=initial)
    assert(not game:play(row) and not game:preview(row))
    assert(not move:activate(to) and not move.preview and not move.selected)
    assert(move:count(from)==2)
    assert(move:activate(B.id("b1")))
    local played,_,knight = move:activate(B.id("c3"))
    assert(played and #knight.evidence.moves==1 and not knight.evidence.moves[1].site)
    game:close()
    assert(move:count(from)==0)
end

return publication
