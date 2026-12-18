-- Exercise both trusted game declarations and separately installed Abilities, including
-- a concept with no current instances and a missing concept referenced from two programs.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local a=require("lua.author")
local lib=arg[1]
local action=R.action("Exhaust",{params="unit:ref",
    requires={{"target",concept="Permanent",parameter="unit"}},apply={}})
local base=D.compose({entities={{id=1}},definitions={D.procedure("Internal","",{})}},action)
local function cast(name,op)
    return D.ability(name,"unit:ref",{a.guard(a.invoke(op,a.arg("unit")),"expected target")})
end
local bad={cast("A","Permanent"),D.ability("B","",{a.invoke("Internal")})}
local seen={}
local ok,issues=C.check(lib,base,bad,function(row) seen[#seen+1]=row end)
assert(not ok and #issues==3 and #seen==3 and seen[1]==issues[1])
local first=issues[1]
assert(first.code=="compile.unknown_definition" and first.constraint=="Permanent" and first.role=="concept")
assert(first.message:find("Permanent is undefined",1,true) and first.hint:find("subject:ref",1,true))
assert(first.action=="Exhaust" and first.parameter=="unit" and first.requirement=="target")
assert(issues[2].operation=="A" and issues[2].kind=="ability" and issues[2].constraint=="Permanent")
assert(issues[3].code=="compile.private_operation" and issues[3].constraint=="Internal")
assert(not pcall(S.open,lib,base))
local native=S.last_diagnostic(lib)
assert(native.code==first.code and native.operation=="Exhaust.check.target" and native.instruction==2)
assert(native.stage=="compile" and native.attempt==0 and native.outcome=="rejected")
local complete=D.compose(base,{definitions={R.concept("Permanent",{where=function() return false end})}})
assert(not C.check(lib,complete,bad[2]))
assert(not C.check(lib,complete,{extra=bad[2]}))
assert(not C.check(lib,complete,{[1]=bad[1],[3]=bad[2]}))
assert(C.check(lib,complete,{bad[1]},function() error("unexpected failure") end))
assert(S.open(lib,complete):query(1,"Exhaust.allowed",{1})==0)
assert(#base.definitions==#complete.definitions-1)


local function expect(code,book)
    local valid,rows=S.check(lib,book)
    assert(not valid and #rows==1 and rows[1].code==code,rows[1] and rows[1].message)
    return rows[1]
end
local rule=D.rule("after","Observe","Signal",{a.set(a.actor(),"score",1)})
local row=expect("compile.unknown_field",{entities={{id=1}},definitions={D.fact("Signal","")},rules={rule}})
assert(row.operation=="Observe" and row.target=="Signal" and row.constraint=="score")
expect("compile.missing_body",{entities={{id=1}},definitions={{kind="command",name="Play"}}})
expect("compile.invalid",D.compose(complete,{definitions={D.fact("Permanent","")}}))
expect("compile.unknown_route",D.compose(complete,{definitions={D.query("Route","","bool",a.routed("Missing",1))}}))
local mismatch=expect("compile.invalid",D.compose(complete,{definitions={
    D.ability("Wrong","",{a.discard(a.invoke("Permanent",1))}),
}}))
assert(mismatch.opcode=="call" and mismatch.operand=="Permanent" and mismatch.hint:find("Permanent"))
expect("compile.authoring",function() error("bad authoring input") end)
local accepted,errors=C.check(lib,complete,function(api) return {api.Absent{}} end)
assert(not accepted and errors[1].unpublished[1]=="Absent")
assert(C.check(lib,complete,function(api) assert(not api.Absent) return {} end))
assert(C.check(lib,dofile("../../examples/strata/rulebook/game.lua"),dofile("../../examples/strata/rulebook/expansion.lua")))
