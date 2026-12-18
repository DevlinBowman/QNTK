-- A user prompt can share an option prefix without being a generated
-- selection. Stale progress evidence must not describe the next prompt.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local progress=require("lua.progress")
local function verify(records)
    local name="Options.Manual"
    local game={entities={{id=1}},records=records,definitions={
        D.command("Ask","",{},"int",a.prompt(name,a.actor(),0,2)),
    }}
    local s=require("lua.strata").open(arg[1],game)
    assert(s:submit(1,"Ask",{}))
    local q=assert(s:pending(1))
    C.equal("original name",q.name,name)
    C.equal("plain prompt",q.options,nil)
    local evidence={revision=s:revision(),request=q.id+1,chooser=1,terminal=false,
        automatic=0,wakeups=0,viable=0,complete=true,mandatory=true}
    C.equal("stale prompt",progress.assess(s,evidence),nil)
    evidence.request=q.id
    C.equal("current prompt",progress.assess(s,evidence).operation,name)
    C.equal("plain answer",s:answer(1,q,2),2)
    C.recover(s)
end
verify({})
verify({Selection={["Options.Manual"]={mode="list",prompt="Unrelated"}}})
