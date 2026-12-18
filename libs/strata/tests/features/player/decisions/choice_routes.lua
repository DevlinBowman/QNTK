-- Traverse one opaque branch on demand. Only final offers can reach execution,
-- and changing the revision revokes every outstanding branch and selection.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local bind=require("lua.viewer")
local s=S.open(arg[1],{entities={{id=1},{id=2}},fields={{"points","int",0}},definitions={
    D.query("Mine","","bool",a.eq(a.actor(),a.ref(1))),
    D.command("Put","value:int",{
        a.guard(a.lt(0,a.arg("value")),"negative"),
        a.set(a.actor(),"points",a.arg("value")),
    }),
}})
local calls=0
local function children()
    calls=calls+1
    return {{command="Put",args={3},data={amount=3}},{command="Put",args={-1}}}
end
local surface={disclosure="legal",fields={},candidates=function()
    return {{command="Put",label="Pick",probe={query="Mine"},expand=children}}
end}
local x,y=bind(s,1,surface),bind(s,2,surface)
local view={version=1,kind="view"}
local root=x(view).routes[1]
assert(calls==0 and root.more and root.name=="Pick" and not root.expand and #y(view).routes==0)
local ask={version=1,kind="choices",revision=0,route=root.route}
assert(not y(ask) and not x{version=1,kind="submit",id="bad",revision=0,route=root.route})
local page=x(ask)
assert(#page.routes==1 and not page.routes[1].more and not page.routes[1].args)
page.routes[1].data.amount=999
assert(x(ask).routes[1].data.amount==3 and calls==1 and s:revision()==0)
local use={version=1,kind="submit",id="move",revision=0,route=page.routes[1].route}
assert(x(use).revision==1 and x(use).revision==1 and s:get(1,"points")==3)
assert(not x(ask))
x(view)
ask.revision=1
assert(not x(ask))
