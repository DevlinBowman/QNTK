-- A one-sided watch needs no additional selector or expiry scope.
-- Spending its last use must leave the other subject's watch untouched.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one=a.ref(1)
local snapshot=S.WatchSnapshot("Watch",{kind=7,subject=one})
local book=S.compose({entities={{id=1},{id=2}},definitions={
    D.command("Register","who:ref",{},"ref",S.Bindings.assign{
        kind=7,anchor=one,subject=a.arg("who"),origin=a.id(one),strength=3,uses=1,
    }),
    D.command("Consume","",{a.invoke("Watch.commit",a.invoke("Watch.capture"))}),
}},S.Bindings.library(1),snapshot)
local s=require("lua.strata").open(arg[1],book)
local first=assert(s:submit(1,"Register",{1}))
local second=assert(s:submit(1,"Register",{2}))
C.list("matches first",s:query_items(1,"Watch.matches",{}),{first})
C.command(s,1,"Consume",{})
s=C.recover(s)
C.list("spent",s:query_items(1,"Watch.matches",{}),{})
C.equal("unrelated",s:get(second,"uses"),1)
C.equal("scope default",s:get(second,"untilScope"),0)
