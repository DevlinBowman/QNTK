-- Translate algebraic squares for the headless player. Every decision,
-- including a claim on a proposed move, is one native command.
local Strata = require("strata")
local C = require("chess")
local rules = require("rules.game")
local position = require("position")
local result = require("adjudicate")
local coordinates = require("setup")

return function(library,start)
    local session = Strata.open(library or os.getenv("QNTK_STRATA"),rules(start))
    local game = {}
    local turn
    local function refresh()
        turn = session:at(nil,C.Position.state,C.Turn)
        game.result,game.winner = result(session,turn)
    end
    local function submit(command,args)
        local ok,why = session:submit(turn,command,args)
        if not ok then return nil,why end
        refresh()
        return true
    end
    local function cell(name)
        return session:query(turn,C.Board.cellsAt,{coordinates(name)})[1]
    end
    local function play(command,from,to,piece)
        if type(from)~="string" or type(to)~="string" then return nil,"expected squares" end
        local ok,source,target = pcall(function() return cell(from),cell(to) end)
        if not ok then return nil,"invalid square" end
        local code = 0
        if piece~=nil then
            local known,value = pcall(C.Piece.code,C.Piece,piece)
            if not known then return nil,"invalid promotion" end
            code = value
        end
        return submit(command,{source,target,code})
    end
    function game:inspect() return session:fork() end
    function game:position() return position(session) end
    function game:Move(...) return play(C.Move,...) end
    function game:Resign() return submit(C.Resign,{}) end
    function game:ClaimDraw(from,to,piece)
        if from==nil and to==nil and piece==nil then return submit(C.ClaimDraw,{C.Position.state,C.Position.state,0}) end
        return play(C.ClaimDraw,from,to,piece)
    end
    refresh()
    return game
end
