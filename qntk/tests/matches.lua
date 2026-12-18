-- Use a second rulebook to check the framework without a board, a turn
-- field, an application window or any chess-specific conventions.
local qntk = require("qntk")
local courier = require("examples.strata.courier.game")
local library = arg[1]
local deliveries = qntk.View.facts("deliveries","Delivered",function(entry,actor,session)
    if entry.actor~=actor then return end
    local calls = session:explain(entry.event).calls
    return {depot="Depot "..entry.inputs.to,started=calls[#calls].revision}
end):withReceipts()
local surface = {
    disclosure="legal",
    candidates={{command="Dispatch",args={3}}},
    describe=function(id) return {name="Depot "..id} end,
    fields={deliveries,{key="credit",project=function(s) return s:get(1,"credit") end}},
}
local game = {
    rules=courier.build,surface=surface,undo=true,
    save={name="delivery",format="courier-v1"},
}

local function resume()
    local options = {library=library,backend=qntk.memoria.memory()}
    local match = assert(qntk.match(game,options))
    local ui = match:controls()
    assert(not (ui.host or ui.session or ui.saved or ui.close))
    local publication = ui.decision
    assert(ui==match:controls() and publication==match.decision)
    local first,client = ui.routes[1],match.host:client(1)
    assert(not ui:play({route=first.route}))
    assert(ui.decision==publication)
    local sent,_,start = ui:play(first)
    assert(sent and start.revision==1 and #start.evidence.deliveries==0)
    assert(ui.request and #ui.answers==2 and ui.canUndo and ui.decision~=publication)
    assert(not ui:play(first))
    match:close()
    assert(not client:view() and not ui:play(first) and not ui.view)
    match = assert(qntk.match(game,options))
    ui = match:controls()
    assert(ui.request and not ui.canUndo)
    local row = ui.answers[1]
    local id = row.value
    row.value = ui.answers[2].value
    assert(not ui:preview(row) and not ui:play(row))
    row.value = id
    assert(row.data.name=="Depot 4")
    local before = match.session:save()
    assert(ui:preview(row) and match.session:save()==before)
    local ok,_,answer = ui:play(row)
    assert(ok and ui.view.credit==1 and answer.revision==2)
    local delivery = answer.evidence.deliveries[1]
    assert(delivery.depot==row.data.name and delivery.started==start.revision)
    assert(delivery.evidence.revision==answer.revision)
    assert(ui:undo() and ui.view.credit==0 and ui.request and #ui.view.deliveries==0)
    assert(not ui:play(row) and not ui:undo())
    assert(ui:play(ui.answers[2]) and ui:restart())
    assert(not ui.request and ui.view.credit==0 and not ui.canUndo)
    match:close()
end

local function conflicts()
    local options = {library=library,backend=qntk.memoria.memory()}
    local first = assert(qntk.match(game,options))
    assert(first:play(first.routes[1]))
    local second = assert(qntk.match(game,options))
    assert(second:play(second.answers[1]))
    local state = first.session:save()
    local prior,row = first.decision,first.answers[1]
    for _,operation in ipairs({"undo","restart"}) do
        local ok,code,receipt,issue = first[operation](first)
        assert(not ok and code=="stale" and not receipt)
        assert(issue.code==code and issue.key==game.save.name and issue.message)
    end
    assert(first.canUndo and first.session:save()==state)
    assert(first.decision==prior)
    local ok,issue,receipt,detail = first:play(row)
    assert(not ok and issue=="stale" and not receipt)
    assert(detail.code==issue and detail.key==game.save.name and detail.message)
    assert(first.decision~=prior and not first:preview(row))
    assert(first.canUndo and first.session:save()==state and first.request)
    first:close()
    second:close()
    local reopened = assert(qntk.match(game,options))
    assert(reopened.view.credit==1)
    reopened:close()
end

local function unreadable()
    local backend = qntk.memoria.memory()
    local store = qntk.memoria.open {backend=backend,format=game.save.format}
    assert(store:save(game.save.name,"invalid checkpoint"))
    local match,why,message,issue = qntk.match(game,{library=library,backend=backend})
    assert(issue.code==why and issue.key==game.save.name and issue.message==message)
    assert(not match and why and why~="missing")
    assert(store:load(game.save.name)=="invalid checkpoint")
end

local function invalidTurn()
    local bad = {
        rules=courier.build,surface=surface,
        seat=function(s) return s:pending(1) and 3 or 1 end,
    }
    local match = assert(qntk.match(bad,{library=library}))
    local before = match.session:save()
    local ok,issue = match:play(match.routes[1])
    assert(not ok and issue and match.session:save()==before)
    assert(match.seat==1 and #match.routes==1)
    match:close()
end

local function failedRebind()
    local failing = false
    local match = assert(qntk.match({
        rules=courier.build,surface=surface,
        seat=function()
            if failing then error("seat temporarily unavailable") end
            return 1
        end,
    },{library=library}))
    local ui,before = match:controls(),match.session:save()
    local row,client = ui.routes[1],match.host:client(1)
    failing = true
    local ok,first,second = ui:play(row)
    assert(not ok and first and second and not ui.decision and not client:view())
    assert(not ui:play(row) and not match:recover() and match.session:save()==before)
    failing = false
    assert(match:recover() and not ui:play(row) and ui:play(ui.routes[1]) and ui.request)
    match:close()
    assert(not match:recover())
end

local function independent()
    local bare = {rules=courier.build,surface=surface}
    local first = assert(qntk.match(bare,{library=library}))
    local second = assert(qntk.match(bare,{library=library}))
    assert(not first:play(second.routes[1]))
    assert(first:play(first.routes[1]) and first.request and not second.request)
    assert(not first:undo())
    first:close()
    second:close()
end

assert(not package.loaded.forma and not package.loaded.memoria)
independent()
failedRebind()
invalidTurn()
assert(not package.loaded.memoria and not package.loaded.forma)
resume()
conflicts()
unreadable()
assert(qntk.strata==require("lua.strata") and qntk.porta==require("porta"))
assert(not package.loaded.forma)
print("QNTK passed: independent matches, scoped controls, pending answers, stale rows, rollback and recovery")
