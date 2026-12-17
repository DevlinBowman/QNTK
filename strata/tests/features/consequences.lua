-- Exercise the same discovery and measurement outside Quali. Only a helper's
-- executable publication changes between the two versions of this game.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.content")
local S=require("lua.strata")
local Prose=require("lua.prose")
local unit,n=a.arg("unit"),a.arg("n")

local function visible(name)
    return D.context(D.fact(name,"who:ref actual:int"),{
        who={role="subject"},actual={role="quantity"},
    })
end

local function book(event)
    local helper=D.procedure("Record","unit:ref n:int",{
        a.when(a.lt(0,n),{
            a.discard(a.publish(event,unit,n)),a.emit(event,a.ref(2),7),
        }),
        a.emit("Private",unit,5),
    })
    local extra=D.scope(D.procedure("Bonus","unit:ref",{
        a.emit("Delivered",unit,100),a.emit("BonusPaid",unit,1),
    }),"action")
    local action=D.scope(D.procedure("Ship","unit:ref n:int",{
        a.invoke("ShipHelper",unit,n),a.invoke("Bonus",unit),a.queue(a.actor(),"Notify",unit),
    },"int",34),"action")
    return {
        entities={{id=1},{id=2}},fields={{"points","int",0}},
        routes={D.route("Recording",1,"Record")},
        definitions={
            visible("Delivered"),visible("Returned"),visible("BonusPaid"),
            D.fact("Private","who:ref actual:int"),helper,extra,D.export(action),
            D.procedure("ShipHelper","unit:ref n:int",{a.dispatch("Recording",1,unit,n)}),
            visible("Notified"),D.procedure("Notify","unit:ref",{a.emit("Notified",unit,1)}),
            D.export(D.procedure("Score","n:int",{a.set(a.actor(),"points",n)})),
            D.command("Start","n:int",{a.invoke("Do",a.actor(),n)}),
        },
    }
end

local function award(name,event,subject)
    local step=C.measure(a.invoke("Ship",unit,n),event,subject)
    return D.ability(name,"unit:ref n:int",{a.let("first",step),a.invoke("Score",a.var("first"))})
end

local function check(event,subject,points)
    local base=book(event)
    local reader=Prose.new(base,{aliases={ref={customer={"customer"}}}})
    local preview=assert(reader:measurement("Ship",event,subject))
    assert(preview.quantity=="actual" and preview.subject==subject)
    assert(not reader:measurement("Ship",event,"n"))
    assert(not reader:measurement("Ship","BonusPaid","unit"))
    assert(not reader:measurement("Bonus","BonusPaid","unit"))
    for _,row in ipairs(C.describe(base,{occurrences=true})) do
        if row.name=="Ship" then
            assert(#row.produces==1 and row.produces[1]==event)
            row.produces[1]="Private"
        end
    end
    local original=award("Do",event,subject)
    local game=C.install(base,original)
    assert(original.body[1].inputs[1].op=="measure")
    assert(#C.describe(game)==2 and #C.describe(base)==2)
    local again=C.install(game,award("Again",event,subject))
    assert(#again.definitions==#game.definitions+1)
    local s=S.open(arg[1],again)
    assert(s:submit(1,"Start",{3}) and s:get(1,"points")==points)
    assert(s:submit(1,"Start",{0}) and s:get(1,"points")==0)
    assert(s:save()==s:replay():save())
end

check("Delivered","unit",3)
check("Delivered",nil,10)
check("Returned","unit",3)
local changed=book("Returned")
for _,name in ipairs({"Delivered","Private","BonusPaid","Notified"}) do
    assert(not pcall(C.install,changed,award("Do",name,"unit")))
end
assert(not pcall(C.install,changed,award("Do","Returned","n")))
local private=C.measure(a.invoke("Bonus",unit),"BonusPaid")
assert(not pcall(C.install,changed,D.ability("Do","unit:ref",{a.let("x",private)})))
changed.definitions[2]=D.context(D.fact("Returned","who:ref actual:int cost:int"),{
    who={role="subject"},actual={role="quantity"},cost={role="quantity"},
})
assert(not pcall(C.install,changed,award("Do","Returned","unit")))
local reader=Prose.new(changed,{aliases={ref={customer={"customer"}}}})
local preview,why=reader:measurement("Ship","Returned","unit")
assert(not preview and why:find("ambiguous quantity",1,true))
