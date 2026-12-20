-- The rulebook, restored session and desktop projection must agree even
-- when a caller bypasses the example's headless convenience methods.
local C = require("chess")
local open = require("game")
local surface = require("surface")
local Squares = require("squares")
local adjudicate = require("adjudicate")

local function square(s,name)
    return Squares.cell(s, C.Setup.first, name)
end

local function result(s,expected,winner)
    local turn = s:at(nil, C.Position.state, C.Position.turn)
    local outcome = C.Result.outcomes[s:query(turn,C.Result,{})]
    assert(outcome.reason.name==expected)
    assert((outcome.winner and s:query(turn,outcome.winner,{}))==winner)
    local reason,seat = adjudicate(s,turn)
    assert(reason==expected and seat==winner)
    for _,field in ipairs(surface(s).fields) do
        if field.key=="ending" then assert(field.project(s,turn)==expected) end
        if field.key=="winner" then assert(field.project(s,turn)==winner) end
    end
end

local function repetition(lib)
    local cycle = open(lib)
    for m in ("b1c3 g8f6 c3b1 f6g8 b1c3 g8f6 c3b1"):gmatch("%S+") do
        assert(cycle:Move(m:sub(1,2),m:sub(3)))
    end
    assert(not cycle:ClaimDraw())
    assert(cycle:ClaimDraw("f6","g8"))
    assert(cycle.result=="ClaimDraw" and cycle:position().board.f6)
    assert(#cycle:inspect():events(C.Move)==7)
    local K,R = C.King,C.Rook
    local rights = open(lib,{armies={{e1=K,h1=R},{e8=K,h8=R}}})
    local before = rights:position().key
    for m in ("h1h2 h8h7 h2h1 h7h8"):gmatch("%S+") do
        assert(rights:Move(m:sub(1,2),m:sub(3)))
    end
    assert(rights:position().key~=before and rights:position().visits==1)
end

local function closed(game,from,to)
    local live = game:inspect()
    assert(game.result)
    for _,s in ipairs({live,live:restore(live:save()),live:replay()}) do
        result(s,game.result,game.winner)
        local turn,before = s:at(nil, C.Position.state, C.Position.turn),s:save()
        local args={square(s,from),square(s,to),0}
        assert(s:query(turn,C.Move.admitted,args)==0)
        assert(not s:submit(turn,C.Move,args))
        assert(not s:submit(turn,C.Resign,{}))
        assert(not s:submit(turn,C.ClaimDraw, C.ClaimDraw.current))
        assert(s:save()==before)
    end
end

return function(lib)
    repetition(lib)
    local fresh = open(lib)
    local s = fresh:inspect()
    assert(s:defines(C.ClaimDraw))
    assert(s:query(1,C.Stalemate,{})==0 and s:query(1,C.Checkmate,{})==0)
    assert(not pcall(s.query,s,1,C.Stalemate,{0}))
    assert(#s:query(1,C.Move.choices.target,{square(s,"e3")})==0)
    assert(fresh:Resign())
    assert(fresh:inspect():query(1,C.Stalemate,{})==0)
    assert(fresh.winner==2)
    closed(fresh,"e2","e4")

    local K,R = C.King,C.Rook
    local armies = {{e1=K,a1=R},{e8=K}}
    local proposed = open(lib,{armies=armies,quiet=99})
    local before = proposed:inspect():save()
    assert(not proposed:ClaimDraw("a1","b2") and proposed:inspect():save()==before)
    assert(proposed:ClaimDraw("a1","a2"))
    local saved = proposed:inspect()
    assert(saved:revision()==1 and #saved:events(C.ClaimDraw)==1)
    assert(#saved:events(C.Move)==0 and #saved:events(C.Played)==0)
    assert(proposed:position().quiet==99 and proposed:position().board.a1)
    assert(proposed.winner==nil)
    closed(proposed,"a1","a2")
    local limit = open(lib,{armies=armies,quiet=149})
    assert(limit:Move("a1","a2"))
    closed(limit,"e8","e7")
    closed(open(lib,{armies={{e1=K},{e8=K}}}),"e1","e2")
    local cycle = open(lib)
    for m in ("b1c3 g8f6 c3b1 f6g8 "):rep(4):gmatch("%S+") do
        assert(cycle:Move(m:sub(1,2),m:sub(3)))
    end
    assert(cycle.result=="Repetition" and cycle:position().visits==5)
    closed(cycle,"e2","e4")
end
