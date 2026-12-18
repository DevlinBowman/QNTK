-- Run identical moves through the LÖVE callbacks and compare serialized
-- Strata results, including capture cancellation and a promotion modal.
local B = require("rules.board")
local layout = require("ui.screen")
local pad,other = {},{}

local function start(qntk,open,fen,profile,backend)
    local game = open(fen,backend)
    local page = game:controls()
    local screen = qntk.screen(layout(page),profile)
    require("qntk.application.events")(love,function() return screen end)
    screen:draw()
    return game,screen
end

local function button(key)
    love.gamepadpressed(pad,key)
    love.gamepadreleased(pad,key)
end

local function key(k)
    love.keypressed(k)
    love.keyreleased(k)
end

local function moves()
    return {
        function()
            button("a")
            button("dpup")
            button("dpup")
            button("a")
        end,
        function()
            key("return")
            key("up")
            key("up")
            key("return")
        end,
        function()
            love.mousepressed(404,556,1)
            love.mousemoved(404,396,0,-160)
            love.mousereleased(404,396,1)
        end,
        function()
            love.touchpressed(11,404,556)
            love.mousepressed(404,556,1,true)
            love.touchmoved(11,404,396)
            love.touchreleased(11,404,396)
            love.mousereleased(404,396,1,true)
        end,
        function()
            love.gamepadpressed(pad,"x")
            love.update(.4)
            button("dpup")
            button("dpup")
            love.gamepadreleased(other,"x")
            love.gamepadreleased(pad,"x")
        end,
        function()
            love.keypressed("space")
            love.update(.4)
            key("up")
            key("up")
            love.keyreleased("space")
        end,
        function()
            love.touchpressed(21,404,556)
            love.touchreleased(21,404,556)
            love.touchpressed(22,404,396)
            love.touchreleased(22,404,396)
        end,
    }
end

local function equivalence(qntk,open)
    local expected
    for i,move in ipairs(moves()) do
        local game,screen = start(qntk,open)
        local decision = game.decision
        move()
        assert(game.view.turn==2 and #game.view.moves==1,"device path "..i)
        assert(game.view.board[B.id("e4")]==B.pawn and game.decision~=decision)
        expected = expected or game.session:save()
        assert(expected==game.session:save(),"inconsistent move "..i)
        screen:draw()
        assert(not screen.input.preview and not screen.input.move.selected and not screen.input.pickup)
        screen:close()
        game:close()
    end
end

local function cancellation(qntk,open)
    local game,screen = start(qntk,open)
    local before = game.session:save()
    love.gamepadpressed(pad,"x")
    love.update(.4)
    button("dpup")
    assert(screen.input.preview.id==B.id("e3"))
    love.joystickremoved(pad)
    love.gamepadreleased(pad,"x")
    assert(not screen.input.preview and not screen.input.move.selected)
    love.mousepressed(404,556,1)
    love.mousemoved(404,396,0,-160)
    love.focus(false)
    assert(not screen.input.pickup)
    love.mousereleased(404,396,1)
    assert(game.session:save()==before)
    love.focus(true)
    love.mousepressed(404,556,1)
    love.mousereleased(404,316,1)
    assert(not screen.input.move.selected and game.session:save()==before)
    love.touchpressed(11,404,556)
    love.touchmoved(11,404,396)
    assert(game:restart())
    love.touchreleased(11,404,396)
    screen:draw()
    assert(game.session:save()==before and not screen.input.preview and not screen.input.pickup)
    screen:close()
    game:close()
end

local function stick(qntk,open)
    local game,screen = start(qntk,open,nil,{bindings={accept={gamepad={"y"},keyboard={"f"}}}})
    button("a")
    assert(not screen.input.move.selected)
    key("f")
    love.gamepadaxis(pad,"lefty",-.2)
    assert(not screen.input.preview)
    love.gamepadaxis(pad,"lefty",-.8)
    assert(screen.input.preview.id==B.id("e3"))
    love.gamepadaxis(pad,"lefty",-.45)
    love.update(.36)
    assert(screen.input.preview.id==B.id("e4"))
    love.gamepadaxis(pad,"lefty",0)
    love.update(.5)
    button("y")
    assert(game.view.board[B.id("e4")]==B.pawn)
    screen:close()
    game:close()
end

local function checkHistory(view,kind)
    local move = assert(view.moves[1])
    assert(#view.moves==1 and move.from==B.id("a7") and move.to==B.id("a8"))
    assert(move.side==1 and move.piece==B.pawn and move.promotion==kind)
    assert(view.board[move.to]==kind and view.check==(kind==B.queen or kind==B.rook))
end

local function promote(qntk,open,index,kind)
    -- The extra pawn keeps all four outcomes playable, even after underpromotion.
    local fen = "7k/P7/1p6/8/8/8/8/4K3 w - - 0 1"
    local backend = qntk.memoria.memory()
    local game,screen = start(qntk,open,fen,nil,backend)
    local before = game.session:save()
    screen:press(84,156)
    screen:press(84,76)
    screen:draw()
    local selection = screen.input.move
    local row = assert(selection.choices[kind])
    button("dpup")
    for _=2,index do button("dpright") end
    screen:draw()
    assert(selection.preview.row==row and screen.input.preview.promotion==kind)
    assert(screen.input.preview.check==(kind==B.queen or kind==B.rook))
    assert(game.session:save()==before)
    button("a")
    checkHistory(game.view,kind)
    screen:close()
    game:close()

    local resumed = open(fen,backend)
    checkHistory(resumed.view,kind)
    local ok,reason = resumed:play(row)
    assert(not ok and reason=="stale choice")
    resumed:close()
end

return function(qntk,open)
    equivalence(qntk,open)
    cancellation(qntk,open)
    stick(qntk,open)
    local catalog = require("pieces.catalog")
    for index,piece in ipairs(require("chess").Pawn.promotion.choices) do
        promote(qntk,open,index,catalog.code(piece))
    end
    print("Device equivalence, held actions, handoff, disconnect, stick and promotion passed")
end
