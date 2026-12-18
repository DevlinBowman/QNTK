-- Exercise the same legacy readers and automatic upgrade used by a desktop
-- launch. Include a capture whose outcome depends on a previous move.
local function verify(Q,chess,library,version)
    local B = require("rules.board")
    local backend = Q.memoria.memory()
    local options = {library=library,backend=backend}
    local old = Q.memoria.open {backend=backend,format="chess-"..version}
    local legacy = Q.strata.open(library,require("migrations."..version..".game")())
    local line = {"e2e4","a7a6","e4e5","d7d5","e5d6","b8c6","g1f3","a6a5","f1e2","a5a4","e1g1"}
    for i,move in ipairs(line) do
        local from,to = B.id(move:sub(1,2)),B.id(move:sub(3,4))
        assert(legacy:submit(2-i%2,"Move",{from,to,0}))
    end
    assert(require("memoria.strata")(old,"chess"):save(legacy))
    local match = assert(Q.match(chess,options))
    assert(match.seat==2 and #match.view.moves==#line and #match.routes>0)
    assert(match.session:get(B.id("d6"),"unit")==B.id("e2"))
    assert(match.session:get(B.id("d5"),"unit")==0)
    assert(#match.view.captures==1 and match.view.captures[1].square==B.id("d5"))
    assert(match.view.moves[5].site=="movement.4")
    assert(match.session:get(B.id("f1"),"unit")==B.id("h1"))
    local king = match.session:occurrence(match.session:events("KingStep")[1])
    assert(king.application.definition==require("chess").Move.Castle.symbol.id)
    local expected = match.session:save()
    match:close()
    local current = Q.memoria.open {backend=backend,format=chess.save.format}
    local reopened = assert(Q.match(chess,options))
    assert(current:inspect("chess").generation==2 and reopened.session:save()==expected)
    assert(reopened:play(reopened.routes[1]) and current:inspect("chess").generation==3)
    reopened:close()
end

return function(Q,chess,library)
    verify(Q,chess,library,"v1")
    verify(Q,chess,library,"v2")
    verify(Q,chess,library,"v3")
    verify(Q,chess,library,"v4")
end
