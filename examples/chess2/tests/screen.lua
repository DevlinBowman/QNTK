-- Drive real Forma regions against its graphics fixture without opening a window.
_G.love = {}
local g = require("tests.support.graphics.surfaces")()

-- Use the actual PNG dimensions so Forma validates the atlas and a missing
-- file fails even when the example is run outside the SDK checkout.
local newImage = g.newImage
function g.newImage(path)
    local file = assert(io.open(path,"rb"))
    local header = file:read(24)
    file:close()
    assert(header:sub(2,4)=="PNG" and header:sub(13,16)=="IHDR")
    local image = newImage(path)
    function image:getDimensions()
        return header:byte(19)*256+header:byte(20),header:byte(23)*256+header:byte(24)
    end
    return image
end
-- Public Pixel has one em of advance per character, including spaces.
local font = g.newFont(12)
function g.newFont(path,size,hinting,dpi)
    assert(path=="assets/fonts/PublicPixel.otf")
    local file = assert(io.open(path,"rb"))
    file:close()
    assert(hinting=="mono" and dpi==1 and size%1==0)
    local face = require("tests.support.graphics.text").font(size,size)
    function face:setFilter(min,mag)
        assert(min=="nearest" and mag=="nearest")
        self.pixel = true
    end
    return face
end
function g.getFont() return font end
function g.getDimensions() return 1000,720 end
local function noop() end
g.line,g.polygon,g.circle,g.setLineWidth = noop,noop,noop,noop
function g.getShader() return g.shader end
local newShader = g.newShader
function g.newShader(code)
    local shader = newShader(code)
    local send = shader.send
    function shader:send(key,value)
        self[key] = value
        send(self,key,value)
    end
    return shader
end
local mount = require("qntk").screen
local layout = require("ui.screen")
local B = require("ui.coordinates")

local function displayed(screen,expected)
    local before = g.count
    screen:draw()
    for i=before+1,g.count do
        if g.printed[i].text==expected then return end
    end
    error("Missing text: "..expected)
end

local function artwork()
    assert(#g.images==7 and #g.samples==33)
    local board = g.samples[1]
    assert(board.object.min=="nearest" and board.quad.w==132 and board.quad.x==14)
    local poses = {}
    for i=2,33 do
        local sample = g.samples[i]
        assert(sample.object.mag=="nearest" and sample.shader)
        local quad = sample.quad
        assert(quad.w==16 and quad.h==16)
        poses[quad] = true
    end
    local count = 0
    for _ in pairs(poses) do count = count+1 end
    assert(count==12)
end

local function opening(screen)
    displayed(screen,"White to move")
    artwork()
    require("tests.pixels")(screen,g)
    require("tests.animation").opening(screen,g)
    require("tests.pickup")(screen,g)
    displayed(screen,"Animations")
    displayed(screen,"Art by GCHOC / bz.gamedev")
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
    local Chess = require("chess")
    local choices = Chess.Promotion.choices
    assert(#screen.input.move.order==#choices)
    for index,piece in ipairs(choices) do
        local kind = Chess.Piece:code(piece)
        assert(screen.input.move.order[index]==kind and screen.input.move.choices[kind])
    end
    screen:draw()
    screen:point(747,239)
    assert(screen.input.preview.check)
    screen:point(933,239)
    assert(not screen.input.preview.check)
    click(933,239)
    assert(screen.input.match.view.board[B.id("a8")]==B.knight)
    assert(not screen.input.move.choices and not screen.input.preview)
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
    assert(screen.input.move.selected==B.id("e2"))
    screen:point(404,396)
    displayed(screen,"Preview   e2 – e4")
    screen:leave()
    assert(not screen.input.preview and screen.input.move.selected==B.id("e2"))
    click(404,396)
    assert(game.view.turn==2 and game.view.board[B.id("e4")]==B.pawn)
    displayed(screen,"Black to move")
    assert(not screen.input.guide.pieces[B.id("e4")].active)
    click(755,650)
    displayed(screen,"White to move")
    assert(game.view.turn==1 and #game.view.moves==0)
    click(404,556)
    click(404,396)
    click(324,156)
    click(324,316)
    require("tests.animation").threats(screen,g)
    click(900,650)
    assert(game.view.turn==1 and #game.view.moves==2)
    click(900,650)
    assert(game.view.turn==1 and #game.view.moves==0)
    screen:close()
    for _,image in ipairs(g.images) do assert(image.released) end
    game:close()
    local C = require("chess")
    game = open({armies={{e1=C.King,a7=C.Pawn},{h8=C.King}}})
    screen = mount(layout(game:controls()))
    promotion(screen,click)
    screen:close()
    game:close()
end
