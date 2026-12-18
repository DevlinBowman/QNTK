-- A rule's recorded trigger must agree with the program whose publication
-- actually runs it. A second compatible fact cannot take its place.
local S=require("lua.standard.symbols")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local C=require("tests.contracts.check")
local early=S.define("Fact","Early")
local late=S.define("Fact","Late")
local function build(reference)
    return {entities={{id=1}},definitions={
        D.fact(early,""),D.fact(late,""),D.fact("Notice",""),
        D.command("First","",{a.emit(early)}),D.command("Second","",{a.emit(late)}),
    },rules={D.rule("after","Observe",reference,{a.emit("Notice")})}}
end

local raw=build(early)
raw.rules[1].on=late.name
C.rejects("inconsistent rule target",Session.open,arg[1],raw)
C.rejects("inconsistent rule target",function() S.catalog():compile(raw) end)
local function broken(change)
    local book=S.catalog():compile(build(early))
    change(book.rules[1],book.records.Symbol["Rule.Observe"],book.records.SymbolUsers)
    C.rejects("rule observation",Session.open,arg[1],book)
    assert(not Session.check(arg[1],book))
end
broken(function(rule) rule.on,rule.observes=late.name,late end)
broken(function(rule) rule.phase="before" end)
broken(function(_,node) node.contract.on=late.name end)
broken(function(_,node) node.contract.phase="before" end)
-- The graph can agree in both directions and still describe the wrong phase.
broken(function(_,node,users)
    for index,edge in ipairs(node.uses) do
        if edge.id==early.id then
            edge.site="before"
            for _,row in ipairs(users["1."..early.id]) do
                if row.id==node.id and row.index==index then row.site="before" end
            end
        end
    end
end)
for _,reference in ipairs({early,early.name}) do
    local s=Session.open(arg[1],S.catalog():compile(build(reference)))
    C.command(s,1,"Second",{})
    assert(#s:events("Notice")==0)
    C.command(s,1,"First",{})
    for _,session in ipairs({s,C.recover(s),s:replay()}) do
        C.only(session,"Notice")
        local node=S.describe(session,"Rule.Observe")
        assert(node.contract.on==early.name and node.contract.phase=="after")
        assert(node.uses[1].id==early.id and node.uses[1].site=="after")
    end
end
