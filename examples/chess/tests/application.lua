-- Drive the standard window adapter at half size using the headless Forma
-- fixture. Use a transient game so no player save is opened by the test.
return function(qntk,chess)
    local game = {rules=chess.rules,players=chess.players,seat=chess.seat,surface=chess.surface}
    local layout = require("ui.screen")
    local controls
    local g = love.graphics
    local dimensions = g.getDimensions
    g.getDimensions = function() return 500,400 end
    qntk.run {
        game=game,
        screen=function(player)
            controls = player
            return layout(player)
        end,
    }
    love.load()
    love.draw()
    love.mousepressed(202,298,2)
    love.mousepressed(202,218,1)
    assert(controls.view.turn==1)
    love.mousepressed(202,298,1)
    love.mousemoved(202,218)
    love.mousefocus(false)
    love.keypressed("escape")
    love.mousepressed(202,218,1)
    assert(controls.view.turn==1)
    love.mousepressed(202,298,1)
    love.mousepressed(202,218,1)
    assert(controls.view.turn==2 and #controls.view.moves==1)
    love.quit()
    assert(not controls.view and not controls.session)
    g.getDimensions = dimensions
end
