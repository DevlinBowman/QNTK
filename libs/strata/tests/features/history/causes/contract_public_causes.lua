-- Equal calls and a suspended command must retain distinct public causes.
-- Only approved links survive publication, including after replay.
local S = require("lua.standard")
local a = require("lua.author")
local D = require("lua.standard.definition")
local Player = require("lua.player")
local bind = require("lua.viewer")
local session = require("lua.strata").open(arg[1],{
    entities={{id=1},{id=2}},
    definitions={
        D.command("Run","",{
            a.invoke("Send"),a.invoke("Send"),
            a.discard(a.prompt("amount",a.ref(1),0,1)),a.invoke("Send"),
        }),
        D.procedure("Send","",{a.emit("Signal",99)}),
        D.fact("Signal","internal:int"),D.fact("Scored","amount:int"),
    },
    rules={D.rule("after","Bonus","Signal",{a.emit("Scored",7)})},
})

local function disclose(cause,actor)
    return actor==1 and (cause.name=="Run" or cause.name=="Send" or cause.name=="Signal")
end
local function field(key,event)
    return S.View.facts(key,event,function() return {} end):withReceipts{causes=disclose}
end
local surface = {disclosure="legal",candidates={{command="Run"}},
    fields={field("signals","Signal"),field("scores","Scored"),field("calls","Send")}}
local receipts = S.View.receipts(surface)
local endpoint = bind(session,1,surface)
local first = assert(Player.read(endpoint))
local accepted = assert(first:submit(first.rows[1]))
local pending = assert(Player.read(endpoint))
local before = receipts(pending.state,accepted.revision)
assert(#before.scores==2)
local signal = before.signals[1].evidence.occurrence
local causes = before.scores[1].evidence.causes
assert(#causes==3 and causes[1].occurrence==signal)
assert(not causes[1].name and not causes[1].inputs)
local call,root = causes[2].occurrence,causes[3].occurrence
assert(before.calls[1].evidence.invocation==call)
assert(call~=before.scores[2].evidence.causes[2].occurrence)
assert(root==before.scores[2].evidence.causes[3].occurrence)
local answer = assert(pending:submit(pending.rows[1]))
local state = Player.read(endpoint).state
local after = receipts(state,answer.revision)
assert(#after.scores==1 and after.scores[1].evidence.causes[3].revision==accepted.revision)
assert(#S.View.consequences(surface,state,signal).scores==1)
assert(#S.View.consequences(surface,state,call).scores==1)
assert(#S.View.consequences(surface,state,root).scores==3)
local other = Player.read(bind(session,2,surface)).state
assert(#other.view.scores[1].evidence.causes==0 and #S.View.consequences(surface,other,root).scores==0)
local replay = Player.read(bind(session:replay(),1,surface)).state
local replayRoot = replay.view.scores[1].evidence.causes[3].occurrence
assert(root~=replayRoot and #S.View.consequences(surface,replay,replayRoot).scores==3)
