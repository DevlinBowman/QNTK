-- Exercise grouped methods and a large prompt through a restricted screen.
-- The pending request must survive a checkpoint while old controls expire.
local Q = require("qntk")
local a = require("lua.author")
local D = require("lua.standard.definition")
local function rules()
    return {entities={{id=1}},definitions={
        D.command("Start","",{
            a.undertake({a.may("bid",a.prompt("amount",a.ref(1),0,100000),{a.emit("Bid",a.var("bid"))})}),
        }),
        D.fact("Bid","amount:int"),
    }}
end

local bids = Q.View.facts("bids","Bid",function(entry)
    return {amount=entry.inputs.amount}
end):withReceipts{packets=function() return true end,causes=function(cause) return cause.name=="Start" end}
local game = {
    rules=rules,undo=true,save={name="auction",format="auction-v1"},
    surface={
        disclosure="legal",fields={bids},preview={bids},
        candidates={
            {command="Start",data={member="bid",method="one"}},
            {command="Start",data={member="bid",method="two"}},
        },
    },
}
local options = {library=arg[1],backend=Q.memoria.memory()}
local match = assert(Q.match(game,options))
local ui = match:controls()
local actions = ui:actions()
local first,methods = actions()
assert(ui:accepts(first) and ui.rows[1]==first and not ui.submit and not ui.state)
assert(first==ui.routes[1] and methods[2]==ui.routes[2] and not actions())
assert(not ui:answer(42) and ui:play(methods[2]))
local old = ui.decision
assert(ui.range.min==0 and ui.range.max==100000)
assert(ui:actions()()==ui.answers[1] and ui.answers[1].decline)
assert(not ui:play({answer=ui.request.id,value=42}))
match:close()

match = assert(Q.match(game,options))
ui = match:controls()
local current = ui.decision
assert(current~=old and not ui:answer(42,old))
local saved = match.session:save()
assert(not ui:answer(100001) and ui.decision==current)
local preview,_,result = ui:previewAnswer(42,current)
assert(preview.bids[1].amount==42 and result.view==preview)
assert(match.session:save()==saved and #ui.view.bids==0)
local ok,_,receipt = ui:answer(42,current)
assert(ok and receipt.evidence.bids[1].amount==42 and not ui.range)
local packet = receipt.evidence.bids[1].evidence.packets[1].occurrence
assert(ui:packetMembers(packet).bids[1].amount==42)
local cause = receipt.evidence.bids[1].evidence.causes[1]
assert(cause.revision==1 and type(cause.occurrence)=="string")
assert(ui:consequences(cause.occurrence).bids[1].amount==42)
assert(ui:undo() and ui.range and not ui:previewAnswer(42,current))
assert(not ui:packetMembers(packet))
assert(not ui:answer(42,current) and ui:answer(0))
assert(not ui:packetMembers(packet))
assert(ui.view.bids[1].amount==0)
assert(#ui:consequences(cause.occurrence).bids==0)
match:close()
assert(not ui:consequences(cause.occurrence))
print("Grouped decisions, numeric previews, resume and undo passed")
