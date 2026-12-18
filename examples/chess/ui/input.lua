-- Connect square and promotion keys to Move. Chess owns the display
-- preferences, starting focus and visual guide.
local Move = require("qntk").bindRoute(require("rules.route"))
local B = require("rules.board")
local Keys = require("ui.keys")
local Guide = require("ui.guide")
local Input = {}
local nextMode = {native="fine",fine="screen",screen="native"}

local function toggle(input,key)
    if key=="pixelMode" then
        input.pixelMode = nextMode[input.pixelMode]
        return true
    end
    if key=="mobility" or key=="danger" or key=="animations" then
        input[key] = not input[key]
        return true
    end
end

function Input.new(match)
    local input = Move:input(match,{
        value=Keys.value,choiceKey=Keys.promotion,
        undo="undo",restart={key="new",confirm=true},control=toggle,
        index=Guide.index,preview=Guide.preview,
        home=function(ui) return Keys.square(B.id(ui.seat==1 and "e2" or "e7")) end,
        focus=function(guide,id,selected) return guide.pieces[id] or guide.pieces[selected] end,
    })
    input.mobility,input.danger,input.animations = true,true,true
    input.pixelMode = "native"
    input.move = input.selection
    return input
end

return Input
