-- Optional and enumerated executable inputs retain the same Strata
-- operand obligations as required integers, including supplied zero and false.
local Q = require("qntk")
local a = require("lua.author")
local D = require("lua.standard.definition")
local S = require("lua.standard.symbols")
local P = Q.Parameter
local Pay = S.define("Operation","Pay")

local function book(check,value,builder)
    local Work = Q.Action "Work" {amount=check}
    local Charge = Work:define "Charge" {build=builder}
    local Job = Q.Concept "Job" {steps=P.many(Work.check)}
    local job = Job "Policy" {steps={Charge {amount=value}}}
    local graph = S.catalog()
    local parts = Work:compose(job,"steps",{},graph:scope(job))
    local command = D.command("Run","",parts)
    command.declaration = job
    return graph:compile {
        entities={{id=1}},definitions={command,D.procedure(Pay,"amount:int",{})},
    }
end

local function dropped(check,value)
    local ok,why = pcall(book,check,value,function() return a.invoke(Pay,3) end)
    assert(not ok and tostring(why):find("Policy.steps.1.amount",1,true),tostring(why))
end

local function retained(check,value)
    local rules = book(check,value,function(use,_,derive)
        if use.amount==nil then return a.invoke(Pay,3) end
        return a.invoke(Pay,a.add(derive("amount"),1))
    end)
    local s = Q.strata.open(arg[1],rules)
    assert(s:submit(1,"Run",{}))
    local function inspect(session)
        local event = session:occurrence(session:events("Pay")[1])
        local use = S.describe(session,event.application.owner).applications[event.application.site]
        assert(use.values.amount==value and event.inputs.amount==(value and value+1 or 3))
    end
    inspect(s)
    inspect(s:restore(s:save()))
    inspect(s:replay())
end

local int = P.integer(0,9)
for _,check in ipairs({int,P.optional(int,1),P.optional(int),P.oneOf {0,7}}) do
    dropped(check,7)
    dropped(check,0)
    retained(check,7)
    retained(check,0)
end
dropped(P.optional(P.oneOf {true,false}),false)
retained(P.optional(int),nil)
assert(not pcall(P.inputs,{amount=P.optional(int)}))
print("Supplied optional and enumerated scalar obligations passed")
