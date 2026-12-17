-- Exercise the same v1 reader and automatic upgrade used by a desktop
-- launch. Include a capture whose outcome depends on a previous move.
return function(Q,chess,library)
    local B = require("rules.board")
    local backend = Q.memoria.memory()
    local options = {library=library,backend=backend}
    local old = Q.memoria.open {backend=backend,format="chess-v1"}
    local legacy = Q.strata.open(library,require("migrations.v1.game")())
    for i,move in ipairs({"e2e4","a7a6","e4e5","d7d5","e5d6"}) do
        local from,to = B.id(move:sub(1,2)),B.id(move:sub(3,4))
        assert(legacy:submit(2-i%2,"Move",{from,to,0}))
    end
    assert(require("memoria.strata")(old,"chess"):save(legacy))
    local match = assert(Q.match(chess,options))
    assert(match.seat==2 and #match.view.moves==5 and #match.routes>0)
    assert(match.session:get(B.id("d6"),"unit")==B.id("e2"))
    assert(match.session:get(B.id("d5"),"unit")==0)
    assert(match.view.moves[5].site=="movement.4")
    local expected = match.session:save()
    match:close()
    local current = Q.memoria.open {backend=backend,format=chess.save.format}
    local reopened = assert(Q.match(chess,options))
    assert(current:inspect("chess").generation==2 and reopened.session:save()==expected)
    assert(reopened:play(reopened.routes[1]) and current:inspect("chess").generation==3)
    reopened:close()
end
