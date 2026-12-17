-- A two-axis reversal must match both components before applying its
-- additional guard. A partial match remains an ordinary new command.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one=a.ref(1)
local scope=S.Takeback.scope("Step",{commands={"Shift"},changes={{subject=one,fields={"x","y"}}}})
local defs={
    D.command("Shift","dx:int dy:int allowed:bool",{
        scope:inverse("Shift",{"dx","dy"},{a.guard(a.arg("allowed"),"blocked")}),
        a.set(one,"x",a.add(a.get(one,"x"),a.arg("dx"))),
        a.set(one,"y",a.add(a.get(one,"y"),a.arg("dy"))),
    }),
}
local game=S.compose({entities={{id=1}},fields={{"x","int",0},{"y","int",0}},definitions=defs},scope)
local s=require("lua.strata").open(arg[1],game)
C.command(s,1,"Shift",{2,3,1})
local before=s:save()
local ok,why=s:submit(1,"Shift",{-2,-3,0})
assert(not ok and why:find("blocked",1,true))
C.unchanged("failed inverse",s,before)
for _,axis in ipairs({1,2}) do
    local partial=s:fork()
    local delta={-2,-3,0}
    delta[axis]=0
    local preview=partial:probe(1,{{command="Shift",args=delta}})[1]
    C.equal("partial reversal",preview.ok,true)
    C.command(partial,1,"Shift",delta)
    C.equal("x",partial:get(1,"x"),axis==1 and 2 or 0)
    C.equal("y",partial:get(1,"y"),axis==2 and 3 or 0)
    C.recover(partial)
end
C.command(s,1,"Shift",{-2,-3,1})
C.equal("undo x",s:get(1,"x"),0)
C.equal("undo y",s:get(1,"y"),0)
C.recover(s)
