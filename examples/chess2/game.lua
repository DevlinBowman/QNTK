-- The match owns adjudication. Only committed positions count toward
-- repetition. A proposed claim runs on a fork and never plays that move.
local Strata = require("strata")
local C = require("chess")
local rules = require("rules.game")
local position = require("position")

local adjudicate = require("adjudicate")

local function find(p,from,to,promotion)
    for _,move in ipairs(p.moves) do
        if move.from==from and move.to==to and move.promotion==promotion then return move end
    end
end

local function preview(session,current,from,to,promotion)
    local move = find(current,from,to,promotion)
    if not move then return nil,"illegal move" end
    local branch = session:fork()
    assert(branch:submit(current.turn,move.command,move.args))
    return branch,position(branch)
end

return function(library,start)
    local session = Strata.open(library or os.getenv("QNTK_STRATA"),rules(start))
    local decide,claim = adjudicate.new()
    local game = {}
    local current
    local function commit(s,p)
        session,current = s,p
        game.result,game.winner = decide(s,p)
    end
    function game:inspect() return session:fork() end
    function game:position()
        local p = position(session)
        p.visits = current.visits
        if self.result then p.moves = {} end
        return p
    end
    function game:Move(from,to,promotion)
        if self.result then return nil,"game over" end
        local branch,p = preview(session,current,from,to,promotion)
        if not branch then return nil,p end
        commit(branch,p)
        return true
    end
    function game:Resign()
        if self.result then return nil,"game over" end
        assert(session:submit(current.turn,C.Resign,{}))
        self.result,self.winner = C.Resign.name,3-current.turn
        return true
    end
    function game:ClaimDraw(from,to,promotion)
        if self.result then return nil,"game over" end
        local p = current
        if from or to or promotion then
            local branch,trial = preview(session,current,from,to,promotion)
            if not branch then return nil,trial end
            p = trial
        end
        if not claim(p) then return nil,"no claim" end
        self.result = C.ClaimDraw.name
        return true
    end
    commit(session,position(session))
    return game
end
