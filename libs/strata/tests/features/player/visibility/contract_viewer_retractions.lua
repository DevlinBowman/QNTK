-- Advertise corrections only when the host asks. A deliberately optimistic
-- query does not authorize execution or disclose a hidden refusal.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local viewer=require("lua.viewer")
local one=a.ref(1)
local scope=S.Takeback.scope("Personal",{
    commands={"Mark"},changes={{subject=one,fields={"mark"}}},
})
local game=S.compose({entities={{id=1}},fields={{"mark","int",0}},definitions={
    D.command("Mark","",{a.set(one,"mark",1)}),
    D.command("Undo","",{scope:undo("Mark")}),
    D.command("Blocked","",{a.guard(false,"internal")}),
    D.query("Show","","bool",true),
    D.query("People","who:ref","list",a.list(a.arg("who"))),
}},scope)
local s=require("lua.strata").open(arg[1],game)
C.command(s,1,"Mark",{})
local surface={disclosure="legal",
    fields={{key="people",query="People",args={1},fields={}}},
    feedback={Blocked={Blocked={internal="closed"}}},
    candidates=function() return {
        {command="Undo",reportTakeback=true},{command="Undo"},
        {command="Blocked",label="Unavailable",probe={query="Show"}},
        {command="Blocked",label="Closed"},
        {command="Mark",expand=function() return {} end,reportTakeback=true},
    } end,
}
local call=viewer(s,1,surface)
local read={version=1,kind="view"}
local message={version=1,kind="preview",revision=1}
local function refuses(reason)
    local before=s:save()
    local value,why=call(message)
    C.equal("viewer refusal",value,nil)
    C.equal("public reason",why,reason)
    C.unchanged("unavailable route",s,before)
end
refuses("stale view")
local frame=call(read)
C.equal("projected items",#frame.view.people,1)
C.equal("disclosed undo",frame.routes[1].takeback,true)
C.equal("private undo",frame.routes[2].takeback,nil)
C.equal("unprobed expansion",frame.routes[4].takeback,nil)
C.equal("public label",frame.blocked[1].name,"Closed")
C.equal("mapped reason",frame.blocked[1].reason,"closed")
message.route=frame.routes[3].route
refuses("unavailable")
message.kind,message.id="submit","retry"
refuses("unavailable")
message.route=frame.routes[1].route
C.equal("successful retry",call(message).revision,2)
C.equal("corrected value",s:get(1,"mark"),0)
message.id,message.revision="next",2
refuses("stale view")
C.recover(s)
