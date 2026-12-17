-- A shared declaration must describe each finished book independently.
-- Failed linking, later authoring and detached edits cannot rewrite another book.
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local graph=S.catalog()
local owner=S.define("Action","Deliver")
local first=S.define("Operation","Stamp")
local second=S.define("Operation","Weigh")
local scope=graph:scope(owner)
local mark=S.define("Pattern","Mark",{literals={shape="string"}})
scope:application("seal",mark,{values={shape="circle"}})

local function compile(op)
    return graph:compile{entities={{id=1}},definitions={
        D.command(owner,"",{a.invoke(op)}),D.procedure(op,"",{}),
    }}
end

local original=compile(first)
local foreign=S.define("Pattern","Mark")
assert(not pcall(graph.records,graph,{definitions={
    D.procedure(second,"",{}),{name="Conflict",declaration=foreign},
}}))
assert(not graph:records().Symbol[second.id])
scope:application("extra",mark,{values={shape="square"}})
local revised=compile(second)
local function check(book,present,missing,count)
    local s=Session.open(arg[1],book)
    local node=S.describe(s,owner)
    assert(#node.uses==count+1 and node.uses[#node.uses].id==present.id)
    assert(#S.usedBy(s,mark)==count and S.usedBy(s,present)[1].id==owner.id)
    local C=require("tests.contracts.check")
    C.rejects("unknown record",S.describe,s,missing)
    C.rejects("unknown record",s.record,s,"SymbolProgram",missing.name)
    assert(node.applications.seal.values.shape=="circle")
    assert((node.applications.extra~=nil)==(count==2))
    C.recover(s)
end
check(original,first,second,1)
check(revised,second,first,2)
revised.records.Symbol[owner.id].applications.seal.values.shape="mutated"
check(compile(first),first,second,2)
check(original,first,second,1)
