-- Work can supply the identity of a live entity to a fragment. Verify
-- the projected argument survives dispatch, recording and replay.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local subject=a.arg("subject")
local base=D.ability("Base","subject:ref",{})
local report=D.ability("Record","subject:id",{a.invoke("Publish",subject)})
local program=S.Program.define("Parts",{report})
local params="subject:ref parts:list"
local run=program.attach(1,"Apply","parts",base,{base={subject},work=params})
local book={
    entities={{id=1},{id=2},{id=3,[program.field]=1}},
    definitions={
        base,report,D.fact("Seen","who:id"),
        D.export(D.procedure("Publish","subject:id",{a.emit("Seen",subject)})),
        D.procedure("Apply",params,run.apply),
        D.command("Run","subject:ref",{a.invoke("Apply",subject,a.list(a.ref(3)))}),
    },
}
local s=require("lua.strata").open(arg[1],D.compose(book,program))
C.command(s,1,"Run",{2})
C.equal("fragment identity",C.only(s,"Seen").who,2)
C.recover(s)
