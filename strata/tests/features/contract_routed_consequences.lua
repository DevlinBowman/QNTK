-- Discovery must include every possible dispatch destination while each
-- execution credits only the chosen route's public facts to the caller.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local M=require("lua.standard.consequences")
local C=require("tests.contracts.check")
local function fact(name)
    return D.context(D.fact(name,"n:int"),{n={role="quantity"}})
end
local function helper(name)
    return D.procedure(name,"",{a.emit(name.."Paid",1)})
end
local book=D.compose({entities={{id=1}},definitions={
    helper("Left"),helper("Right"),fact("LeftPaid"),fact("RightPaid"),
    D.command("Choose","key:int",{a.invoke("Send",a.arg("key"),a.actor())}),
},routes={D.route("Paths",1,"Left"),D.route("Paths",2,"Right")}},
R.action("Send",{params="key:int who:ref",requires={},public=true,apply={a.dispatch("Paths",a.arg("key"))}}))
local index=M.index(book)
local function fails(reason,fn,...)
    local ok,why=pcall(fn,...)
    assert(not ok and why:find(reason,1,true),tostring(why))
end
for _,invalid in ipairs({"Missing","Left"}) do
    fails("expected a public occurrence",M.fact,index,invalid)
end
fails("expected a public action",M.action,index,"LeftPaid")
fails("no public subject",M.resolve,index,"Send","LeftPaid","who")
local s=require("lua.strata").open(arg[1],book)
for key,name in ipairs({"LeftPaid","RightPaid"}) do
    local measure=M.resolve(index,"Send",name)
    C.equal("public amount",measure.quantity,"n")
    C.command(s,1,"Choose",{key})
    C.equal("routed fact",C.only(s,name).n,1)
end
C.fault(s,1,"Choose",{3},"unknown route key for Paths")
C.recover(s)
-- An incomplete setup is inspectable before admission, but a missing
-- family cannot supply any known public consequences.
local incomplete=M.index({definitions=book.definitions})
C.equal("no route",next(incomplete.produces("Send")),nil)
