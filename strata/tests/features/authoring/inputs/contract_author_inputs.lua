-- Keep expression walking separate from admission. A bound symbol can be
-- inspected before linking, but cannot slip into executable instructions.
local a=require("lua.author")
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one=a.ref(1)
local kind=S.define("Concept","Piece")
local slot=S.binding("item",kind)
local function fails(reason,fn,...)
    local ok,why=pcall(fn,...)
    assert(not ok and why:find(reason,1,true),tostring(why))
end
C.equal("binding name",tostring(slot),"item")
fails("invalid symbol kind",S.define,"!","Action")
fails("expected a stable symbol name",S.define,"Action","")
fails("reserved symbol field",S.define,"Action","Test",{[1]=true})
fails("invalid binding name",S.binding,"1bad",kind)
fails("reserved binding field",S.binding,"test",kind,{id="other"})
local steps={a.emit("Selected",slot)}
local seen={}
a.visit(steps,function(token) seen[#seen+1]=token.op end)
C.list("bound leaves",seen,{"emit"})
fails("expected a Strata expression",a.lower,steps)
fails("expected a declared constant",a.constant,kind,3)
fails("expected a direct question",a.forced,a.invoke("Prompt"))

-- A fallback must never disappear before the linker can inspect it.
-- Lua also forwards all returns of a step builder in the final position.
local branch={a.emit("Selected",one)}
local fallback={a.guard(false,"missing permission")}
local function both() return branch,fallback end
fails("no fallback branch",a.when,false,branch,fallback)
fails("no fallback branch",a.when,false,both())
fails("exactly two arguments",a.when,true,branch,nil)
fails("exactly two arguments",a.when,true)
local conditional=a.when(false,branch)
C.equal("false condition",conditional.inputs[1],false)
C.equal("branch preserved",conditional.steps,branch)
local empty=a.lower({a.when(true,{})})
C.equal("empty branch closes",empty[#empty].op,"end")
for _,op in ipairs({a.copy_pending,a.copy_cancelled,a.copy_resolved}) do
    fails("incomplete copy override",op,one,one,nil,"who",1)
    fails("incomplete copy override",op,one,one,"Job",nil,1)
    fails("incomplete copy override",op,one,one,"Job","who")
    C.equal("false override",op(one,one,"Job","flag",false).inputs[3],false)
end
local identity=S.define("Field","unit")
local token=a.last_at("Selected",one,identity)
local code=a.lower({token})
C.equal("member linked",code[2].member,"unit")
C.equal("original symbol",token.member,identity)
local s=require("lua.strata").open(arg[1],{entities={{id=1}},definitions={
    D.fact("Selected","unit:ref"),
    D.command("Auto","",{a.emit("Selected",a.forced(a.choose("only",one,a.list(one))))}),
    D.query("Matches","since:event through:event","event_list",
        a.events_by("Selected","unit",one,a.arg("since"),a.arg("through"))),
}})
for i=1,3 do
    C.command(s,1,"Auto",{})
    C.equal("single candidate",s:pending(1),nil)
end
s=C.recover(s)
local events=s:events("Selected")
C.list("explicit bounds",s:query_items(1,"Matches",{events[1],events[2]}),{events[2]})
