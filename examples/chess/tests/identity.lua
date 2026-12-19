-- Exercise identical-looking actions across distinct publications, input
-- owners and bindings. Focus cannot authorize a retired decision.
local Keys = require("ui.keys")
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
    assert(played and #knight.evidence.moves==1 and knight.evidence.moves[1].site=="movement.1")
    game:close()
    assert(move:count(from)==0)
end

local function namedAction(qntk)
    local F = qntk.forma
    local Button = F.button {}
    local seen = {}
    local layout = {
        width=1000,height=720,
        body=Button {id="unit",width=80,height=80},
        input={activate=function(_,key,intent) seen[#seen+1] = {key,intent} end},
    }
    local screen = qntk.screen(layout,{bindings={inspect={keyboard={"return"},mouse={1}}}})
    local pad = {}
    screen:draw()
    screen:press(40,40)
    screen.router:press("keyboard","keyboard","return")
    screen.router:release("keyboard","return")
    screen.router:press("gamepad",pad,"a")
    screen.router:release(pad,"a")
    assert(#seen==3)
    for _,event in ipairs(seen) do assert(event[1]=="unit" and event[2]=="inspect") end
    screen:close()
    assert(not pcall(qntk.screen,layout,{bindings={one={keyboard={"i"}},two={keyboard={"i"}}}}))
end

local function duplicate(qntk)
    local function option(id) return {data={from="a",to=1,choice=id}} end
    local rows = {option(0),option(0)}
    local model = {routes=rows,decision={}}
    local fields = {source="from",target="to",choice="choice"}
    assert(not pcall(qntk.selection,model,fields))
    rows[2] = option("0")
    local selection = qntk.selection(model,fields)
    assert(selection:activate("a") and selection:activate(1))
    assert(selection.choices[0]==rows[1] and selection.choices["0"]==rows[2])
    assert(Keys.promotion(5)~=Keys.square(5))
    assert(not Keys.value(Keys.promotion(5)) and not Keys.value(Keys.square(5),true))
end

return function(qntk,open)
    publication(qntk,open)
    namedAction(qntk)
    duplicate(qntk)
    print("Identity checks passed for routes, undo, typed alternatives and named actions")
end
