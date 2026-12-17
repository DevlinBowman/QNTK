-- A legal proposal can end in a committed veto. Ordinary rejection, protected
-- scopes and speculation must never spend the selected response.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local engine=require("lua.strata")
local root,unit=a.ref(1),a.ref(2)
local veto=S.Veto("Stopped",{scope=root,reason="intercepted"})
local transfer=D.proposal("Transfer","amount:int",{
    a.guard(a.lt(0,a.arg("amount")),"invalid amount"),
},{a.set(unit,"fuel",a.arg("amount"))})
local apply=a.invoke("Transfer",4)
local book=S.compose({
    entities={{id=1},{id=2}},fields={{"fuel","int",0}},
    definitions={
        veto.protect(transfer,11,a.list(unit)),
        D.command("Grant","",{},"ref",a.invoke("Bind",11,root,unit,1,0,0)),
        D.command("Send","amount:int",{a.invoke("Transfer",a.arg("amount")),a.set(root,"fuel",5)}),
        D.command("Protected","",{a.mandatory({apply})}),
        D.command("Atomic","",{a.discard(a.attempt("Transfer",4))}),
        D.command("Valued","",{apply},"int",7),
        D.command("Ask","",{a.invoke("Transfer",a.prompt("value",root,1,5))}),
    },
},S.Bindings.library(1),veto)

local s=engine.open(arg[1],book)
local id=assert(s:submit(1,"Grant",{}))
local before=s:save()
local function player_branch()
    local branch=s:fork()
    local endpoint=require("lua.viewer")(branch,1,{
        disclosure="legal",fields={},preview={},feedback={Send={Transfer={intercepted="stopped"}}},
        candidates=function() return {{command="Send",args={4}}} end,
    })
    local view=endpoint{version=1,kind="view"}
    assert(view.routes[1].outcome=="stopped")
    local msg={version=1,kind="preview",revision=1,route=view.routes[1].route}
    assert(endpoint(msg).outcome=="stopped" and branch:save()==before)
    msg.kind,msg.id="submit","one"
    local receipt=assert(endpoint(msg))
    assert(receipt.outcome=="stopped" and receipt.revision==2)
    assert(endpoint(msg).outcome=="stopped" and branch:revision()==2)
    assert(#branch:events("Stopped")==1 and branch:get(2,"fuel")==0)
    assert(branch:save()==branch:replay():save())
end
player_branch()
local candidates={{command="Send",args={4}},{command="Send",args={0}}}
local mask=s:viability(1,candidates)
assert(not mask[1] and mask.vetoed[1] and not mask[2] and not mask.vetoed[2])
local projected=s:probe(1,candidates)
assert(projected[1].status=="vetoed" and projected[1].diagnostic.subject==1)
assert(projected[2].status=="blocked" and s:save()==before)
for _,command in ipairs({"Protected","Atomic","Valued"}) do
    local ok,_,signal=s:submit(1,command,{})
    assert(not ok and signal.status=="blocked" and s:save()==before)
end
s:watch_progress(function(session)
    return {revision=session:revision(),terminal=false,automatic=0,wakeups=0,viable=0}
end)
local accepted,reason,signal=s:submit(1,"Send",{4})
assert(not accepted and reason=="intercepted" and signal.status=="vetoed" and signal.committed)
assert(signal.operation=="Transfer" and signal.source==1 and s:get(1,"fuel")==0)
assert(s:get(2,"fuel")==0 and s:revision()==2 and #s:events("Stopped")==1)
local receipt=veto.inspect(s,s:events("Stopped")[1])
assert(receipt.binding==id and receipt.source==1 and receipt.kind==11)
assert(#receipt.targets==1 and receipt.targets[1]==2)
assert(s:submit(1,"Send",{4}) and s:get(2,"fuel")==4 and s:get(1,"fuel")==5)
assert(s:submit(1,"Grant",{}) and s:submit(1,"Ask",{}))
s=s:restore(s:save())
local ok,_,reply=s:answer(1,s:pending(1),2)
assert(not ok and reply.committed and not s:pending(1) and s:get(2,"fuel")==4)
assert(s:save()==s:replay():save())
