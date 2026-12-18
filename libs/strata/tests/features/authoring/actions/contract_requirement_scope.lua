-- Opposite unconditional requirements on one argument are impossible.
-- A nested guard that can be skipped is not evidence of a dead ability.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local flag=a.arg("flag")
local one,two=a.ref(1),a.ref(2)
local function ready(id) return a.get(id,"ready") end
local book=D.compose({
    entities={{id=1,ready=true},{id=2}},fields={{"ready","bool",false}},
    definitions={
        D.ability("Conditional","flag:bool",{
            a.when(flag,{a.guard(false,"conditional")}),a.guard(true,"valid"),
        }),
        D.ability("Never","",{a.guard(a.negate(true),"always")}),
        D.command("Check","flag:bool",{a.invoke("Conditional",flag)}),
        D.command("Try","",{a.invoke("Never")}),
    },
},R.action("Switch",{params="flag:bool",requires={
    {"on",flag},{"off",a.negate(flag)},{"ready",ready(one)},{"other",a.negate(ready(two))},
    {"same",a.negate(ready(one))},
},apply={}}))
local valid,errors,warnings=engine.check(arg[1],book)
assert(valid and #errors==0)
local conflicts={}
for _,issue in ipairs(warnings) do
    C.equal("warning type",issue.code,"logic.impossible_requirement")
    conflicts[issue.requirement]=issue.conflict or issue.operation
end
C.equal("only unconditional contradictions",#warnings,3)
C.equal("literal contradiction",conflicts.always,"Never")
C.equal("argument conflict",conflicts.off,"on")
C.equal("same subject",conflicts.same,"ready")
local s=engine.open(arg[1],book)
C.command(s,1,"Check",{false})
C.command(s,1,"Check",{true},"conditional")
C.command(s,1,"Try",{},"always")
C.recover(s)
