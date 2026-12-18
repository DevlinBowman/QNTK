-- Exercise public proposals, admission, projection and receipt history
-- with only a Strata session and two independently bound viewers.
local S = require("lua.standard")
local a = require("lua.author")
local D = require("lua.standard.definition")
local bind = require("lua.viewer")
local Player = require("lua.player")
local route = S.Route "Send" {source="origin",target={input="dest",as="to"},choice="rate"}
local rates = S.Options {3,7}
local params = "origin:ref dest:ref rate:int"
local session = require("lua.strata").open(arg[1],{
    entities={{id=1},{id=2}},
    definitions={
        D.query("Sites","origin:ref","list",a.list(a.ref(2))),
        D.query("Linked","origin:ref dest:ref","bool",a.eq(a.arg("dest"),a.ref(2))),
        D.command("Send",params,{
            a.guard(a.eq(a.arg("rate"),3),"unsupported rate"),
            a.emit("Sent",a.arg("origin"),a.arg("dest"),a.arg("rate")),
            a.emit("Sent",a.arg("origin"),a.arg("dest"),a.arg("rate")),
        }),
        D.fact("Sent",params),
    },
})
local history = route:history("log","Sent"):withReceipts()
local private = S.View.facts("mine","Sent",function(entry,actor)
    if actor==entry.actor then return {rate=entry.inputs.rate} end
end):withReceipts()
local function surface(s)
    return {
        disclosure="legal",fields={history,private},preview={history},
        candidates=route:candidates(s,{
            sources=function() return {1} end,targets="Sites",
            choices=function() return rates:values() end,
        }),
    }
end

local fields = route:fields()
fields.target = "changed"
assert(route:fields().target=="to")
local spec = surface(session)
local receipts = S.View.receipts(spec)
local incoming = S.View.incoming(session,1,"Linked",{{sources={1},targets={1,2}}})
assert(not incoming[1] and incoming[2][1]==1)
assert(#spec.candidates({},1)==2)
local endpoint = bind(session,1,spec)
local page = assert(Player.read(endpoint))
assert(#page.rows==1 and page.rows[1].data.to==2)
assert(#page:preview(page.rows[1]).view.log==2 and session:revision()==0)
for revision=1,2 do
    local accepted = assert(page:submit(page.rows[1]))
    assert(accepted.revision==revision)
    assert(not pcall(receipts,page.state,revision))
    page = assert(Player.read(endpoint))
    local evidence = receipts(page.state,revision)
    assert(#evidence.log==2 and #evidence.mine==2 and #page.state.view.log==revision*2)
    assert(evidence.log[1].evidence.occurrence~=evidence.log[2].evidence.occurrence)
    evidence.log[1].rate = 99
    assert(page.state.view.log[1].rate==3)
end
local replay = session:replay()
local other = assert(Player.read(bind(replay,2,surface(replay))))
local seen = receipts(other.state,2)
assert(#seen.mine==0 and #seen.log==2 and #other.state.view.log==4)
