-- Drive real Forma regions against its graphics fixture without opening a window.
_G.love = {}
local fixture = require("tests.text.fixture")
local g = fixture.graphics()
g.newFont = fixture.font
local font = g.newFont(12)
function g.getFont() return font end
function g.getDimensions() return 1000,720 end
local function noop() end
g.line,g.polygon,g.ellipse,g.circle,g.setLineWidth,g.setLineJoin = noop,noop,noop,noop,noop,noop
local mount = require("qntk").screen
local layout = require("ui.screen")
local B = require("rules.board")

local function displayed(screen,expected)
    local before = g.count
    screen:draw()
    for i=before+1,g.count do
        if g.printed[i].text==expected then return end
    end
    error("Missing text: "..expected)
end

local function opening(screen)
    displayed(screen,"White to move")
    displayed(screen,"20 legal moves")
    local input = screen.input
    assert(input.guide.mobile==10 and input.guide.blocked==6 and input.guide.attacked==0)
    screen:point(84,636)
    displayed(screen,"No legal moves")
    screen:point(84,76)
    displayed(screen,"Waiting for next turn")
    screen:press(950,228)
    assert(not input.mobility and input.danger)
    screen:press(950,258)
    assert(not input.danger)
    screen:press(950,228)
    screen:press(950,258)
    assert(input.mobility and input.danger)
end

local function promotion(screen,click)
    click(84,156)
    click(84,76)
    for kind=2,5 do assert(screen.input.promotion[kind]) end
    screen:draw()
    screen:point(747,239)
    assert(screen.input.preview.check)
    screen:point(933,239)
    assert(not screen.input.preview.check)
    click(933,239)
    assert(screen.input.match.view.board[B.id("a8")]==B.knight)
    assert(not screen.input.promotion and not screen.input.preview)
end

return function(open)
    local game = open()
    local screen = mount(layout(game:controls()))
    local function click(x,y)
        screen:draw()
        screen:press(x,y)
    end
    opening(screen)
    click(404,556)
    assert(screen.input.selected==B.id("e2"))
    screen:point(404,396)
    displayed(screen,"Preview   e2 – e4")
    screen:leave()
    assert(not screen.input.preview and screen.input.selected==B.id("e2"))
    click(404,396)
    assert(game.view.turn==2 and game.view.board[B.id("e4")]==B.pawn)
    displayed(screen,"Black to move")
    assert(not screen.input.guide.pieces[B.id("e4")].active)
    click(755,650)
    displayed(screen,"White to move")
    assert(game.view.turn==1 and #game.view.moves==0)
    click(404,556)
    click(404,396)
    click(900,650)
    assert(game.view.turn==2)
    click(900,650)
    assert(game.view.turn==1 and #game.view.moves==0)
    screen:close()
    game:close()
    game = open("7k/P7/8/8/8/8/8/4K3 w - - 0 1")
    screen = mount(layout(game:controls()))
    promotion(screen,click)
    screen:close()
    game:close()
end
