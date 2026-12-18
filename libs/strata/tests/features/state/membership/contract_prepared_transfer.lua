-- A prepared release moves one member between exclusive zones. Failure
-- after the attach must restore the source order and erase the new link.
local a=require("lua.author")
local S=require("lua.standard")
local C=require("tests.contracts.check")
local D=require("lua.standard.definition")
local defs=S.Definitions()
local any=defs:concept("Piece",{where=function() return true end})
local source=defs:zone("Stock",{owner=any,accepts=any})
local rack=defs:zone("Rack",{owner=any,accepts=any,exclusive=source.exclusive,capacity=1})
local one,two,three=a.ref(1),a.ref(2),a.ref(3)
local link=S.Attachment.define("Mount",{
    unbound=1,container={zone=rack,transfer=true},
    attach={prepare=function(ctx) return {a.invoke(source.remove,one,ctx.member)} end},
})
local book=S.compose({entities={{id=1},{id=2},{id=3},{id=4}},definitions={
    D.command("Load","",{a.invoke(source.add,one,three),a.invoke(source.add,one,a.ref(4))}),
    D.command("Place","ok:bool",{link.attach(three,two),a.guard(a.arg("ok"),"late rejection")}),
}},defs:library(),link)
local s=require("lua.strata").open(arg[1],S.Symbols.catalog():compile(book))
C.command(s,1,"Load",{})
C.command(s,1,"Place",{false},"late rejection")
C.list("source intact",s:query_items(1,source.members.name,{1}),{3,4})
C.list("empty rack",s:query_items(1,rack.members.name,{2}),{})
C.command(s,1,"Place",{true})
s=C.recover(s)
C.list("released",s:query_items(1,source.members.name,{1}),{4})
C.list("mounted",s:query_items(1,rack.members.name,{2}),{3})
