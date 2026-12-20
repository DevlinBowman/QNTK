-- Convert the player's notation into named command inputs. The same
-- rulebook handles actual moves and draw claims based on proposed moves.
local Strata = require("strata")
local C = require("chess")
local rules = require("rules.game")
local position = require("position")
local result = require("adjudicate")
local Squares = require("squares")

local function inputs(session, turn, from, to, piece)
    if type(from) ~= "string" or type(to) ~= "string" then return nil, "expected squares" end

    local source = Squares.cell(session, turn, from)
    local target = Squares.cell(session, turn, to)
    if not source or not target then return nil, "invalid square" end

    local choice = C.Promotion.none
    if piece ~= nil then
        local known, code = pcall(C.Piece.code, C.Piece, piece)
        if not known then return nil, "invalid promotion" end
        choice = code
    end
    return {source = source, target = target, promotion = choice}
end

return function(library, start)
    local session = Strata.open(library or os.getenv("QNTK_STRATA"), rules(start))
    local game = {}
    local turn

    local function refresh()
        turn = position.turn(session)
        game.result, game.winner = result(session, turn)
    end

    local function submit(command, args, reason)
        if not args then return nil, reason end

        local accepted, why = session:submit(turn, command, args)
        if not accepted then return nil, why end
        refresh()
        return true
    end

    function game:inspect() return session:fork() end
    function game:position() return position(session) end
    function game:Move(...) return submit(C.Move, inputs(session, turn, ...)) end
    function game:Resign() return submit(C.Resign, {}) end

    function game:ClaimDraw(from, to, piece)
        if from == nil and to == nil and piece == nil then
            return submit(C.ClaimDraw, C.ClaimDraw.current)
        end
        return submit(C.ClaimDraw, inputs(session, turn, from, to, piece))
    end

    refresh()
    return game
end
