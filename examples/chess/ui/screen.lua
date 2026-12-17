-- Arrange the chess board and panel in one logical space. QNTK mounts
-- the Forma layout and translates window input into the same coordinates.
local F = require("forma")
local Input = require("ui.input")
local board = require("ui.board")
local panel = require("ui.panel")

return function(match)
    local input = Input.new(match)
    local g = love.graphics
    local font = g.newFont(14)
    return {
        width=1000,height=720,x=44,y=36,
        input=input,
        body=F.row {gap=38,board(input),panel(input)},
        underlay=function()
            g.setFont(font)
            g.setColor(.67,.78,.73)
            for i=0,7 do
                g.print(string.char(97+i),36+i*80,650)
                g.print(tostring(8-i),-24,32+i*80)
            end
        end,
    }
end
