-- A host can ask for a field the rulebook never queries. First use builds
-- history for that branch. Repeated reads, forks and rollback must agree.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local root=a.ref(1)
local points=S.Symbols.define("Field","points",{type="int"})
local s=require("lua.strata").open(arg[1],{
    history={mode="replay"},entities={{id=1},{id=2}},
    fields={{"points","int",0},{"hand","list",0}},
    definitions={
        D.procedure("Job","cards:list amount:int",{a.set(root,"points",a.arg("amount"))}),
        D.command("Push","",{
            a.set(root,"points",0),a.set(root,"points",7),a.set(root,"hand",a.list(root)),
        },"event",a.enqueue(root,"Job",a.list(a.ref(2),root),12)),
        D.command("Withdraw","",{a.link(root),a.withdraw(root)}),
        D.command("Cancel","",{a.cancel()}),
        D.command("Run","",{a.resolve()}),
        D.command("Abort","",{a.set(root,"points",17),a.guard(false,"abort")}),
    },
})
local job=assert(s:submit(1,"Push",{}))
local entry=s:occurrence(job,"Job")
local opening=s:occurrence(entry.parent,"Push")
C.equal("root parent",opening.parent,nil)
C.equal("scalar",entry.inputs.amount,12)
entry.inputs.cards[1]=1
C.list("detached inputs",s:occurrence(job).inputs.cards,{2,1})
C.list("raw inputs",s:items(s:inputsAt(job).cards),{2,1})
local copy,withdrawn=s:fork(),s:fork()
C.equal("initial",s:at(entry.parent,1,points),0)
C.command(s,1,"Abort",{},"abort")
C.command(s,1,"Run",{})
C.command(copy,1,"Cancel",{})
C.equal("backfilled field",s:at(job,1,"points"),7)
C.equal("current",s:at(nil,1,points),12)
C.equal("fork",copy:at(nil,1,"points"),7)
local snapshot=s:at(job,1,{"hand",points})
C.equal("snapshot",snapshot.points,7)
snapshot.hand[1]=2
C.list("detached field",s:at(job,1,"hand"),{1})
local function verify(branch,kind)
    local seen={}
    for i=1,branch:size() do
        local row=branch:occurrence(branch:event(i))
        seen[row.kind]=row
    end
    C.equal("depth",seen[kind].depth,1)
    C.equal("no signature",seen.write.inputs,nil)
    C.list("payload",seen[kind].inputs.cards,{2,1})
    C.recover(branch)
end
verify(s,"resolve")
verify(copy,"cancel")
C.command(withdrawn,1,"Withdraw",{})
verify(withdrawn,"withdraw")
