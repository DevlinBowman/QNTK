-- A shared grid shape gives each hero an independent pack. The rulebook alone can create or remove items.
local L=require("lua.standard")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local a=require("lua.author")
local function own(slot)
    return {"own."..slot,a.eq(a.actor(),a.arg(slot)),parameter=slot}
end
local grid=L.Space.grid("Layout",{width=1000,height=1000})
local pack=L.Zone.define("Pack",{
    owner="Hero",accepts="Item",exclusive="Location",grid=grid,capacity=3,visibility="self",
    export={at=true,contains=true,move=true},requires={move={own("owner")}},
})
local gear=L.Relationship.define("Gear",{
    from="Hero",to="Item",exclusive="Location",capacity=1,export={owners=true},
})
local equip=L.transfer("Equip",pack,gear,{public=true,requires={own("from"),own("to")}})
local putBack=L.transfer("PutBack",gear,pack)
local vault=L.Zone.define("Vault",{owner="Hero",accepts="Item",exclusive="Location"})
local reclaim=L.transfer("Reclaim",gear,vault)
local clock=L.Time.clock{name="Round",subject=a.ref(1),field="round",initial="end",stages={
    {name="end",code=1,from={"end"}},
}}
local loan=L.Time.duration("Loan",{clock=clock,stage="end"})
local hero,item=a.actor(),a.arg("item")
local x,y=a.arg("x"),a.arg("y")
local target="item:ref x:int y:int"
local book=L.compose({
    entities={{id=1,hero=true},{id=2,hero=true},{id=3},{id=4},{id=5},{id=6}},
    fields={{"hero","bool",false}},
    rules={
        D.rule("after","StartLoan","Gear.attached",{a.invoke("Loan.start",a.arg("member"),2)}),
        D.rule("after","StopLoan","Gear.detached",{
            a.when(a.lt(0,a.invoke("Loan.remaining",a.arg("member"))),{
                a.invoke("Loan.cancel",a.arg("member")),
            }),
        }),
        D.rule("after","ReturnLoan","Loan.expired",{
            a.let("wearer",a.nth(a.invoke("Gear.owners",a.arg("subject")),1)),
            a.invoke("Reclaim",a.var("wearer"),a.var("wearer"),a.arg("subject")),
        }),
    },
    definitions={
        D.command("EndRound","",{a.invoke("Round.enter.end")}),
        R.concept("Hero",{where=function(id) return a.get(id,"hero") end}),
        R.concept("Item",{where=function(id) return a.negate(a.get(id,"hero")) end}),
        D.command("Store",target,{a.invoke("Pack.add",hero,item,x,y)}),
        D.command("Rearrange",target,{a.invoke("Pack.move",hero,item,x,y)}),
        D.command("Wear","item:ref",{a.invoke("WearItem",hero,item)}),
        D.command("Return",target,{a.invoke("PutBack",hero,hero,item,x,y)}),
    },
},grid,pack,gear,equip,putBack,vault,reclaim,clock,loan)
local api=C.interface(book)
return C.install(book,{
    D.ability("WearItem","hero:ref item:ref",{
        api.Equip{from=a.arg("hero"),to=a.arg("hero"),member=item},
    }),
})
