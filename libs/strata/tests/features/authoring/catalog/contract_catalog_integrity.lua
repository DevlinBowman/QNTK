-- Gameplay is deliberately unchanged by each damaged description. Reject
-- inconsistent identities before a host can trust the corresponding evidence.
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local owner=S.define("Action","Admit")
local mark=S.define("Fact","Stamped")
local seal=S.define("Pattern","Seal",{literals={amount="integer"},expressions={amount=true}})
local graph=S.catalog()
local scope=graph:scope(owner)
scope:application("outer",seal,{values={amount=2}})
local bind=scope:application("inner",seal,{parent="outer",values={amount=a.arg("quantity")}})
bind("output","receipt")
local subject=scope:bind(S.binding("subject",S.define("Concept","Parcel")))
local command=D.command(owner,"subject:ref",{scope:lower(a.emit(mark,subject),"output")})
local function assemble()
    return graph:compile{entities={{id=1}},definitions={command,D.fact(mark,"subject:ref")}}
end
local function broken(reason,damage)
    local book=assemble()
    local records=book.records
    damage(records.Symbol[owner.id],records.SymbolUsers["1."..mark.id],records)
    C.rejects(reason,Session.open,arg[1],book)
    assert(not Session.check(arg[1],book))
end
broken("missing reverse uses",function(_,_,r) r.SymbolUsers=nil end)
broken("missing reverse uses",function(_,_,r) r.SymbolUsers,r.SymbolProgram=nil,nil end)
broken("missing program coverage",function(_,_,r) r.SymbolCatalog=nil end)
broken("missing program owner",function(_,_,r) r.SymbolProgram={} end)
broken("unexpected program owner",function(_,_,r) r.SymbolProgram.Phantom={id=mark.id} end)
broken("missing program owner",function(_,_,r) r.SymbolProgram.Admit=nil end)
broken("reverse use",function(_,users) users[1].site="somewhere" end)
broken("reverse use",function(_,users) users[1].details={application="outer",role="receipt"} end)
broken("reverse use",function(_,_,r)
    local users=r.SymbolUsers["1."..seal.id]
    users[2]=users[1]
end)
broken("application definition",function(node) node.applications.inner.definition=mark.id end)
broken("application parent",function(node) node.applications.outer.parent="inner" end)
broken("expected integer",function(node) node.applications.outer.values.amount="two" end)
broken("expected integer",function(node) node.applications.inner.values.amount=nil end)
broken("expected integer",function(node) node.applications.inner.values.amount={expression="arg",extra=2} end)
broken("unknown literal",function(node) node.applications.inner.values.other=1 end)
broken("application role",function(node) node.applications.inner.role="" end)
-- Valid values and mutually consistent edges may still contradict the
-- application actually expanded by this book's producer.
broken("authored application",function(node) node.applications.outer.values.amount=9 end)
broken("authored application",function(node) node.applications.inner.parent=nil end)
broken("authored application",function(node) node.applications.inner.role="replacement" end)
broken("authored application",function(node) node.applications.inner.values.amount.expression="get" end)
broken("authored binding",function(node) node.bindings.subject.reads[1]="other.inputs.1" end)
broken("authored binding",function(node) node.bindings.subject.type=seal.id end)
broken("authored contract",function(_,_,r) r.Symbol[seal.id].contract.expressions.other=true end)
broken("authored application",function(node,users)
    local row=users[1]
    node.uses[row.index].details.application="outer"
    row.details.application="outer"
end)
broken("program owner",function(_,_,records) records.SymbolProgram.Admit.id=mark.id end)
-- A generated command owns its reference, even without an authored Action.
local function inferred()
    return graph:compile{entities={{id=1}},definitions={
        D.command("Stamp","",{a.emit(mark)}),D.fact(mark,""),
    }}
end
local generated=inferred()
assert(generated.records.SymbolProgram.Stamp.id=="Command.Stamp")
generated.records.SymbolProgram.Stamp.id=mark.id
C.rejects("invalid program owner",Session.open,arg[1],generated)
generated=inferred()
generated.records.SymbolProgram.Stamp=nil
C.rejects("missing program owner",Session.open,arg[1],generated)
local partial=assemble()
partial.records=graph:records()
C.rejects("missing program owner",Session.open,arg[1],partial)

local s=Session.open(arg[1],assemble())
local coverage=s:record("SymbolCatalog","coverage")
assert(coverage.complete and coverage.programs==2)
assert(not graph:records().SymbolCatalog.coverage.complete)
assert(s:submit(1,"Admit",{1}))
local app=s:occurrence(s:events(mark.name)[1]).application
local user=S.usedBy(s,mark)[1]
local edge=S.describe(s,user.id).uses[user.index]
assert(edge.site==app.argument and app.site=="inner" and app.parent=="outer")
