-- Independently corrupt one declared capability, subject mapping or use
-- site. Native admission must reject malformed records before any game opens.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local function build(change)
    local scope=S.Takeback.scope("Order",{
        commands={"Sort"},changes={{subject=a.actor(),orders={"items"}}},
    })
    local step=scope:undo("Sort")
    local undo=D.command("Undo","",{step})
    local record=scope.takebacks.Order
    change(record,step,undo)
    return S.compose({
        entities={{id=1}},fields={{"items","list",0},{"count","int",0}},
        definitions={D.command("Sort","",{}),D.fact("Sorted",""),undo},
    },scope)
end
local function rejects(message,change)
    local game=build(change)
    local ok,reports=engine.check(arg[1],game)
    C.equal("invalid scope",ok,false)
    C.equal("specific scope error",reports[1].message:sub(-#message),message)
    local opened,reason=pcall(engine.open,arg[1],game)
    C.equal("reject invalid catalog",opened,false)
    assert(reason:find(message,1,true),reason)
end
rejects("unknown takeback property",function(r) r.allowed={} end)
rejects("unknown takeback property",function(r) r.commands=true end)
rejects("expected allowed takeback name",function(r) r.commands.Sort=false end)
rejects("expected allowed takeback name",function(r) r.facts.Sorted=1 end)
rejects("invalid takeback subject",function(r) r.orders.items=true end)
rejects("invalid takeback subject",function(r) r.orders.items=0 end)
rejects("empty takeback scope",function(r) r.commands={} end)
rejects("empty takeback scope",function(r) r.orders={} end)
rejects("sparse takeback subjects",function(r) r.orders.items=2 end)
rejects("conflicting takeback permissions",function(r) r.fields.items=1 end)
rejects("ordering requires a list",function(r) r.orders.count=1 end)
rejects("expected takeback fact",function(r) r.facts.Sort=true end)
rejects("expected takeback command",function(r) r.commands.Sorted=true end)
rejects("command outside takeback scope",function(r) r.commands={Undo=true} end)
rejects("unknown takeback scope",function(_,step) step.member="Missing" end)
rejects("invalid takeback mode",function(_,step) step.value=2 end)
rejects("takeback requires a void command",function(_,_,undo) undo.kind="procedure" end)
rejects("takeback requires a void command",function(_,_,undo) undo.result="int" end)
-- An identical inert row cannot grant authority, even under the public
-- inspection name. Reusing a declaration through composition keeps it typed.
local book=build(function() end)
local metadata=build(function() end)
metadata.records.Takeback=metadata.takebacks
metadata.takebacks=nil
local ok,reports=engine.check(arg[1],metadata)
assert(not ok and reports[1].message:find("unknown takeback scope",1,true))
C.rejects("duplicate takeback",S.compose,book,{takebacks=book.takebacks})
local s=engine.open(arg[1],S.compose(book))
local row=s:record("Takeback","Order")
assert(row.commands.Sort and row.orders.items==1)
row.orders.items=2
assert(C.recover(s):record("Takeback","Order").orders.items==1)
C.command(s,1,"Sort",{})
C.command(s,1,"Undo",{})
C.recover(s)
