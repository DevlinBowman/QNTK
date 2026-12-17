-- A failed definition must leave neither children nor inbound links behind.
-- The next admission should see exactly the original vocabulary.
local S=require("lua.standard").Symbols
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local session=require("lua.strata")
local graph=S.catalog()
local original=S.define("Concept","Original")
graph:declare(original)
local other=S.define("Selector","Other",{result=original})
local cycle={}
cycle.self=cycle
local bad=S.define("Example","Pair",{child=other,options=cycle})
for i=1,2 do
    C.rejects("cyclic data",graph.declare,graph,bad)
    local records=graph:records()
    assert(not records.Symbol[bad.id] and not records.Symbol[other.id])
    assert(not graph.selectors.Other and not graph:used(original))
end
local repaired=S.define("Example","Pair",{child=other})
graph:declare(repaired)
local s=session.open(arg[1],graph:compile{entities={{id=1}},definitions={D.command("Go","",{})}})
C.equal("parent",S.usedBy(s,other)[1].id,repaired.id)
C.equal("single reference",#S.usedBy(s,original),1)
local function reject(command)
    C.rejects("NUL",session.open,arg[1],{entities={{id=1}},definitions={command}})
end
reject(D.command("Go\0more","",{}))
reject(D.command("Go","unit:ref\0 extra:int",{}))
C.rejects("NUL",S.define,"Example","Pair\0suffix")
C.rejects("NUL",s.defines,s,"Go\0more")
