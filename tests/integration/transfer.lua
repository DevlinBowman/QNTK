-- Route cargo through a rectangular warehouse. No application-specific
-- identifiers or numeric references should escape the published contract.
local Q = require("qntk")
local a = require("lua.author")
local D = require("lua.standard.definition")
local rates = Q.Options {7,0,3}
local arms = Q.Offsets "Arm" {{2,1},{-2,1},{2,-1},{-2,-1}}
local crate,bay,rate = a.arg("crate"),a.arg("bay"),a.arg("rate")
local grid = Q.Grid {
    source=crate,target=bay,x="column",y="level",width=4,height=2,
    blocked=function(site) return a.eq(a.get(site,"column"),2) end,
}
local rail = grid:lines("Rail",{{"level","column"}})
local Tool = Q.Concept "Tool" {reach=grid.patterns}
local loader = Tool "Loader" {reach=arms}
local trolley = Tool "Trolley" {reach=rail}
local tools = Tool:catalog {[1]=loader,[2]=trolley}

local function reach()
    return grid:match {
        items=tools.items(),field="reach",selector=a.get(crate,"tool"),
    }
end

local S=Q.Std
local queries=S.Definitions()
local Reach=queries:query("Reach","crate:ref bay:ref","bool",reach())
local Crates=queries:query("Crates","","list",a.lookup("tool",tools.code(loader)))
local Bays=queries:query("Bays","crate:ref","list",
    a.filter(a.lookup("level",1),"site",Reach(crate,a.var("site"))))
local delivery=S.Targets.action("Transfer",{
    {name="crate",query=Crates},
    {name="bay",query=Bays,reason="out of reach"},
    {name="rate",options=rates,reason="unknown service"},
})
local transfer=S.Targets.execute(delivery,{apply={
    a.set(crate,"cost",rate),
    a.guard(a.negate(a.eq(bay,a.ref(5))),"closed"),
    a.emit("Sent",crate,bay,rate,99),
}})
local Transfer = Q.Route (delivery) {
    source={input="crate",as="item",reference=true},
    target={input="bay",as="site",reference=true},
    choice={input="rate",as="service"},
}

local function rules()
    return S.Compose({
        fields={{"column","int",0},{"level","int",0},{"tool","int",0},{"cost","int",0}},
        entities={
            {id=1},{id=2,column=1,tool=tools.code(loader)},{id=3,column=3,level=1},
            {id=4,column=2,level=1},{id=5,column=3,level=1},
            {id=6,level=1,tool=tools.code(trolley)},
        },
        definitions={D.fact("Sent",delivery.params.." internal:int")},
    },queries:library(),transfer)
end

local function surface(session)
    local log = Transfer:history("log","Sent"):withReceipts()
    return {
        disclosure="legal",fields={log},preview={log},
        candidates=Transfer:candidates(session),
    }
end

local function contracts(session)
    assert(not pcall(Tool.catalog,Tool,{loader,loader}))
    assert(not pcall(tools.code,Tool "Loader" {reach=arms}))
    assert(not pcall(Tool "Bad",{reach=Q.Offsets "Wide" {{4,1}}}))
    assert(session:query(1,"Reach",{6,4})==1 and session:query(1,"Reach",{6,3})==0)
    assert(rates:contains(0) and not rates:contains(2))
    rates:values()[1] = 1
    assert(rates:values()[1]==7 and not pcall(Q.Options,{3,3}))
    assert(not session:fork():submit(1,"Transfer",{crate=2,bay=3,rate=2}))
    assert(not session:fork():submit(1,delivery,{6,4,7}))
    local index = Q.View.incoming(session,1,"Reach",{{sources={2},targets={3,4,5}}})
    assert(index[3][1]==2 and not index[4] and index[5][1]==2)
    local pair = Q.Route "Pair" {source="left",target="right"}
    local offer = pair:candidates(session,{sources=function() return {2} end,targets="Bays"})
    local rows = offer({},1)
    assert(#rows==2 and rows[1].args.left==2 and rows[1].data.right==3)
end

local function play(match)
    local ui = match:controls()
    local input = Transfer:input(ui,{undo="back"})
    local row = ui.routes[1]
    local item,site = row.data.item,row.data.site
    assert(#ui.routes==3 and item~=2 and site~=3 and not row.data.crate)
    assert(input:grab(item) and input:canDrop(site) and input:activate(site))
    assert(input:home()==7 and input:scope()[0] and input:scope()==input:scope())
    input:point(7)
    local preview = input.preview.view.log[1]
    assert(preview.item==item and preview.site==site and preview.service==7)
    assert(not preview.internal and #ui.view.log==0 and input.preview.row==row)
    local ok,why,receipt = input:activate(7)
    assert(ok and not why and ui.view.log[1].service==7)
    local sent = receipt.evidence.log[1]
    assert(sent.item==item and sent.site==site and sent.service==7 and not sent.internal)
    assert(sent.evidence.occurrence==ui.view.log[1].evidence.occurrence)
    assert(sent.evidence.occurrence~=preview.evidence.occurrence)
    assert(not input:scope() and not input.preview and not ui:play(row))
    assert(input:activate("back") and #ui.view.log==0)
    assert(ui:play(ui.routes[2]))
    input:activate(item)
    assert(not input.selection.selected and ui.view.log[1].service==0)
end

-- The same public offers support a list, a longer ordered path and
-- an immediate or confirmed replacement chosen by the application.
local function bindings(match)
    local ui = match:controls()
    local list = Q.selection(ui,function(row) return {row.route} end)
    local row = ui.routes[1]
    assert(list:point(row.route).row==row and list:activate(row.route))
    local reset = Transfer:input(ui,{restart={key="again",confirm=false}})
    assert(reset:activate("again") and not reset.confirm and #ui.view.log==0)
    local path = Q.selection(ui,{keys={"service","item","site"}})
    local data = ui.routes[1].data
    assert(path:activate(data.service) and path:activate(data.item))
    assert(path.order[1]==data.site and path:activate(data.site))
    local careful = Transfer:input(ui,{restart={key="reset",confirm=true}})
    local prior = ui.decision
    careful:activate("reset")
    assert(careful.confirm and ui.decision==prior)
    assert(careful:activate("reset") and ui.decision~=prior)
end

local game = {rules=rules,surface=surface,undo=true,save={name="cargo",format="cargo-v1"}}
local options = {library=arg[1],backend=Q.memoria.memory()}
local match = assert(Q.match(game,options))
contracts(match.session)
bindings(match)
play(match)
match:close()
local restored = assert(Q.match(game,options))
assert(restored.view.log[1].service==0 and not restored.view.log[1].internal)
restored:close()
print("Warehouse grid, sparse choices, late guards, scoped history, input, undo and recovery passed")
