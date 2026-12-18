-- Join zero, repeated and hidden outcomes to one accepted input. Deliberately
-- hand off to a seat whose visible history disagrees with the submitter's.
local Q = require("qntk")
local D = require("lua.standard.definition")
local a = require("lua.author")
local options = {library=arg[1],backend=Q.memoria.memory()}

local function rules()
    return {
        fields={{"turn","int",1}},entities={{id=1},{id=2}},
        definitions={
            D.fact("Published","viewer:int amount:int internal:int"),
            D.command("Pair","",{
                a.emit("Published",1,7,90),
                a.emit("Published",2,8,91),
                a.emit("Published",1,7,92),
                a.set(a.ref(1),"turn",2),
            }),
            D.command("Empty","",{}),
            D.command("Reject","",{a.emit("Published",1,9,93),a.guard(false,"late")}),
        },
    }
end

local function describe(entry,actor)
    if entry.inputs.viewer==actor then return {amount=entry.inputs.amount} end
end

local facts = Q.View.facts("log","Published",describe)
local surface = {
    disclosure="legal",
    fields={facts:withReceipts{causes=function(cause,actor)
        return actor==1 and cause.name=="Pair"
    end}},
    candidates={{command="Pair"},{command="Empty"},{command="Reject",offer=true}},
}
local game = {
    rules=rules,players=2,surface=surface,undo=true,
    seat=function(session) return session:get(1,"turn") end,
    save={name="outcomes",format="outcomes-v1"},
}

local function pair(ui)
    local row = ui.routes[1]
    local ok,why,receipt = ui:play(row)
    assert(ok and not why and receipt.id and receipt.revision==1)
    assert(ui.seat==2 and #ui.view.log==1 and ui.view.log[1].amount==8)
    local rows = receipt.evidence.log
    assert(#rows==2 and rows[1].amount==7 and rows[2].amount==7)
    for _,value in ipairs(rows) do
        assert(value.evidence.revision==1 and type(value.evidence.occurrence)=="string")
        assert(not value.event and not value.internal and not value.viewer)
    end
    assert(rows[1].evidence.occurrence~=rows[2].evidence.occurrence)
    local cause = rows[1].evidence.causes[1].occurrence
    assert(cause==rows[2].evidence.causes[1].occurrence)
    assert(#ui:consequences(cause).log==0)
    assert(not ui:play(row) and not ui:play(receipt))
    return receipt
end

local function exercise()
    local match = assert(Q.match(game,options))
    local ui = match:controls()
    local before = match.session:save()
    local ok,why,receipt = ui:play(ui.routes[3])
    assert(not ok and why and not receipt and match.session:save()==before)
    local prior = pair(ui)
    assert(ui:undo() and #ui.view.log==0 and ui.seat==1)
    local nextPair = pair(ui)
    assert(prior.evidence.log[1].evidence.occurrence~=nextPair.evidence.log[1].evidence.occurrence)
    local accepted,_,empty = ui:play(ui.routes[2])
    assert(accepted and empty.revision==2 and #empty.evidence.log==0 and #ui.view.log==1)
    local old = ui.view.log[1].evidence.occurrence
    match:close()
    local reopened = assert(Q.match(game,options))
    local row = reopened.view.log[1]
    assert(row.amount==8 and row.evidence.revision==1 and row.evidence.occurrence~=old)
    reopened:close()
end

local function presentation()
    game.seat = nil
    surface.present = function(view) view.log[2] = nil end
    local match = assert(Q.match(game,{library=arg[1],backend=Q.memoria.memory()}))
    local ok,_,receipt = match:play(match.routes[1])
    assert(ok and #receipt.evidence.log==1)
    receipt.evidence.log[1].amount = 0
    assert(match.view.log[1].amount==7)
    match:close()
    surface.fields,surface.present = {facts},nil
    match = assert(Q.match(game,{library=arg[1],backend=Q.memoria.memory()}))
    local played,_,plain = match:play(match.routes[1])
    assert(played and plain.revision==1 and not plain.evidence and not match.view.log[1].evidence)
    match:close()
end

local function unavailableEvidence()
    local localOptions = {library=arg[1],backend=Q.memoria.memory()}
    surface.present = function(view)
        if #view.log==2 then error("submitter projection unavailable") end
    end
    local match = assert(Q.match(game,localOptions))
    local prior,row = match.session:save(),match.routes[1]
    local ok,issue,receipt = match:play(row)
    assert(not ok and issue and not receipt and match.session:save()==prior)
    assert(not match:play(row) and match.seat==1 and #match.view.log==0)
    match:close()
    surface.present = nil
    local reopened = assert(Q.match(game,localOptions))
    assert(reopened.seat==1 and #reopened.view.log==0)
    reopened:close()
end

exercise()
unavailableEvidence()
presentation()
print("Submission receipts passed for handoff, repeats, omissions, rejection, undo and reopen")
