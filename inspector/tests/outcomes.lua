-- Exercise both ends of a command and a fact under a nested procedure.
-- Follow the captured square and verify the original occurrence is intact.
local B = require("rules.board")

local function play(match,move)
    for _,row in ipairs(match.routes) do
        if B.name(row.data.from)..B.name(row.data.to)==move then return assert(match:play(row)) end
    end
    error("Missing move "..move)
end

local function indexed(go)
    for _=1,12 do
        local page = go("root")
        if page.title~="Trace / Reading journal" then return page end
    end
    error("journal did not finish indexing")
end

return function(go,field,browse,match)
    for _,move in ipairs({"e2e4","a7a6","e4e5","d7d5","e5d6"}) do play(match,move) end
    local root = indexed(go)
    local s = match.session
    local before = s:save()
    local action = root.rows[2]
    assert(action.label:find("begin Move") and action.value:find("Captured"),action.value)
    local move = browse(go,root,action.label)
    assert(field(move,"Captured"):find("d5") and field(move,"Moved") and field(move,"PawnStep"))
    local hit = browse(go,move,"Captured")
    assert(hit.tree[#hit.tree-1]:find("begin Transfer"))
    assert(field(hit,"Application")=="Operation.Transfer / entry.Capture")
    assert(field(hit,"source")=="Square e5" and field(hit,"target")=="Square d6")
    assert(field(hit,"square")=="Square d5" and field(hit,"victim")==tostring(B.id("d7")))
    assert(browse(go,hit,"square").title:find("Square d5"))
    hit = go("history")
    assert(browse(go,hit,"step").title:find("PawnStep"))
    local journal = browse(go,go("root"),"Journal")
    local finish = browse(go,journal,journal.rows[1].label)
    assert(finish.title:find("finish Move"))
    assert(browse(go,finish,"Captured").title==hit.title and s:save()==before)
    assert(match:undo())
    local prior = indexed(go)
    assert(not prior.rows[2].value:find("Captured"))
end
