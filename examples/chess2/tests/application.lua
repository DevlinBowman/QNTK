-- Drive the standard window adapter at half size using the headless Forma
-- fixture. Use a transient game so no player save is opened by the test.
return function(qntk,chess)
    local game = {rules=chess.rules,players=chess.players,seat=chess.seat,surface=chess.surface}
    local layout = require("ui.screen")
    local controls,input
    local g = love.graphics
    local dimensions = g.getDimensions
    g.getDimensions = function() return 500,400 end
    qntk.run {
        game=game,
        screen=function(player)
            controls = player
            local page = layout(player)
            input = page.input
            return page
        end,
    }
    local function click(x,y,b)
        love.mousepressed(x,y,b)
        love.mousereleased(x,y,b)
    end
    love.load()
    love.draw()
    require("tests.rebound")(input)
    click(202,298,2)
    click(202,218,1)
    assert(controls.view.turn==1)
    click(202,298,1)
    love.mousemoved(202,218)
    love.mousefocus(false)
    love.keypressed("escape")
    click(202,218,1)
    assert(controls.view.turn==1)
    click(202,298,1)
    click(202,218,1)
    assert(controls.view.turn==2 and #controls.view.moves==1 and not input.flight)
    love.quit()
    assert(not controls.view and not controls.session)
    g.getDimensions = dimensions
end
