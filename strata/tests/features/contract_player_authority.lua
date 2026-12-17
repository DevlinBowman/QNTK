-- Follow admission through player-facing routes and real suspended offers.
-- Only the advertised input may consume a page's retry receipt.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local E=require("lua.strata")
local bind=require("lua.viewer")
local Player=require("lua.player")
local C=require("tests.contracts.check")
local declare=S.Symbols.define
local pick=declare("Action","Pick")
local stock=declare("Query","Stock")
local options=declare("Action","Decide")
local graph=S.Symbols.catalog()
local menu=graph:scope(options):lower(S.Selection.options("way",{
    {id="left",effects={a.emit("Sent",1)}},
    {id="right",effects={a.emit("Sent",2)}},
},a.ref(1)),"route")
local base=E.open(arg[1],graph:compile({
    entities={{id=1},{id=2}},definitions={
        D.query(stock,"","list",a.list(a.ref(2),a.ref(1))),
        D.command(pick,"",{a.emit("Chosen",a.offer("parcel",a.actor(),stock()))}),
        D.command(options,"",{menu}),
        D.command("Bid","low:int high:int",{
            a.may("price",a.prompt("bid",a.actor(),a.arg("low"),a.arg("high")),{a.emit("Sent",a.var("price"))}),
        }),
        D.fact("Sent","n:int"),D.fact("Chosen","item:id"),
    }}))

local function foreign()
    local fake=declare("Action","Pick")
    local query=declare("Query","Stock")
    for _,row in ipairs({fake,{command=fake}}) do
        C.rejects("foreign declaration",Player.read,bind(base,1,{candidates={row}}))
    end
    for _,field in ipairs({{query=query},{query=query,fields={}}}) do
        C.rejects("foreign declaration",bind,base,1,{fields={field}})
    end
    C.rejects("expected a list of arguments",base.submit,base,1,pick,"not arguments")
    C.equal("no unauthorized effect",base:revision(),0)
end

local function route()
    local s=base:fork()
    local endpoint=bind(s,1,{disclosure="legal",candidates={pick,{command=options}},
        describe=function(id) return "package" end,
        fields={{query=stock,key="ids"},{query=stock,describe=function() return "box" end}}})
    local page=assert(Player.read(endpoint))
    local view=page.state.view
    C.equal("same item",view.ids[1],view.Stock[1].id)
    C.equal("opaque identity",type(view.ids[1]),"string")
    local row=page.rows[1]
    C.equal("route name",row.name,"Pick")
    C.equal("choices require expansion",page:choices(row),nil)
    for _,mixed in ipairs({{route=row.route,value=1},{route=row.route,answer="spoof"},{route=row.route,decline=true}}) do
        C.equal("mixed input",page:submit(mixed),nil)
    end
    C.equal("empty input",page:submit(nil),nil)
    assert(page:submit(row))
    local _,why=page:submit(page.rows[2])
    C.equal("different input",why,"conflicting retry")
    local nextPage=assert(Player.read(endpoint))
    C.equal("public detail",nextPage.rows[1].data,"package")
    C.equal("visible choice",nextPage.rows[1].value,view.ids[1])
    assert(nextPage:submit(nextPage.rows[1]))
    C.equal("selected once",C.only(s,"Chosen").item,2)
    C.recover(s)
end

local function offer(low,high)
    local s=base:fork()
    assert(s:submit(1,"Bid",{low,high}))
    s=s:restore(s:save())
    return s,assert(Player.read(bind(s,1,{})))
end

local function bids()
    local large,p=offer(0,1000000)
    C.equal("large bid upper bound",p.range.max,1000000)
    C.equal("only decline enumerated",#p.rows,1)
    C.equal("out of range",p:submit({value=1000001}),nil)
    assert(p:submit({value=0}))
    C.equal("zero bid",C.only(large,"Sent").n,0)
    local closed,empty=offer(1,0)
    C.equal("closed",#empty.rows,1)
    assert(empty:submit(empty.rows[1]))
    C.equal("decline is not zero",#closed:events("Sent"),0)
end

local function named()
    local s=base:fork()
    local endpoint=bind(s,1,{candidates={options}})
    local page=assert(Player.read(endpoint))
    assert(page:submit(page.rows[1]))
    local choice=assert(Player.read(endpoint))
    C.equal("option label",choice.rows[2].name,"right")
    assert(choice:submit(choice.rows[2]))
    C.equal("option effect",C.only(s,"Sent").n,2)
end
foreign()
route()
bids()
named()
