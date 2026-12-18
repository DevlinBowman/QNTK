-- Check typed authoring without the toolkit. A rejected second use must
-- leave the previous role intact and the same scope available for retry.
local S=require("lua.standard")
local P,Symbols=S.Parameter,S.Symbols
local a=require("lua.author")
local D=require("lua.standard.definition")
local Session=require("lua.strata")
local Deliver=Symbols.define("Operation","Deliver")
local Step=S.Action "Step" {amount=P.integer(1,4)}
local Carry=Step:define "Carry" {
    rate=P.optional(P.oneOf {0,7},0),
    build=function(use,context,get)
        if use.amount==3 then
            if context=="build" then error("unavailable") end
            if context=="verify" then use.amount=1 end
            if context=="lower" then return a.invoke(Deliver,0,0) end
        end
        return a.invoke(Deliver,get("amount"),get("rate"))
    end,
}
local Job=S.Concept "Job" {steps=P.many(Step.check)}
local owner=Job "Dispatch" {steps={Carry {amount=2},Carry {amount=3,rate=7}}}
local graph=Symbols.catalog()
local scope=graph:scope(owner)
local keep=Symbols.define("Operation","Existing")
local bind=scope:application("prior",keep)
bind("prior","prior")
local original=graph:records()
local difference=require("lua.symbol.difference")

local function unchanged()
    local path=difference(original,graph:records())
    assert(not path,tostring(path))
end

for _,values in ipairs({{amount=0,rate=0},{amount=5,rate=7},{amount=1,rate=1}}) do
    assert(not pcall(scope.application,scope,"invalid",Carry.symbol,{values=values}))
    unchanged()
end

local function retry(phase)
    local function assemble(part,use)
        if phase=="assemble" and use.amount==3 then error("missing route") end
        return part
    end
    local ok,why=pcall(Step.compose,Step,owner,"steps",phase,scope,assemble)
    assert(not ok and tostring(why):find("steps.2",1,true),tostring(why))
    assert(tostring(why):find("["..phase.."]",1,true),tostring(why))
    unchanged()
    assert(not graph:used(Deliver))
end
for _,phase in ipairs({"build","verify","assemble","lower"}) do retry(phase) end

local parts=Step:compose(owner,"steps",nil,scope)
local run=D.command("Run","",parts)
run.declaration=owner
local rules=graph:compile {entities={{id=1}},definitions={run,D.procedure(Deliver,"amount:int rate:int",{})}}
local function inspect(session)
    local constraints=Symbols.describe(session,Carry.symbol).contract.literalConstraints
    assert(constraints.amount.minimum==1 and constraints.amount.maximum==4)
    assert(constraints.rate.choices[1]==0 and constraints.rate.choices[2]==7)
    assert(#Symbols.usedBy(session,Deliver)==2)
    local events=session:events("Deliver")
    assert(#events==2)
    for i,id in ipairs(events) do
        local row=session:occurrence(id)
        assert(row.application.site=="steps."..i and row.application.definition==Carry.symbol.id)
        assert(row.inputs.amount==i+1 and row.inputs.rate==(i==1 and 0 or 7))
    end
end
local s=Session.open(arg[1],rules)
assert(s:submit(1,"Run",{}))
inspect(s)
inspect(s:restore(s:save()))
inspect(s:replay())
assert(not package.loaded.qntk)
