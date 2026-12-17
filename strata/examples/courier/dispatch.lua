-- Dispatch a parcel to a depot with space. The selected parcel determines
-- which depot is excluded, even when selection is suspended and restored.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local define=S.Symbols.define
local Parcel=define("Concept","Parcel")
local Depot=define("Concept","Depot")
local Packages=define("Selector","Packages",{result=Parcel,query=define("Query","Parcels")})
local Destinations=define("Selector","Destinations",{
    result=Depot,anchor=Parcel,query=define("Query","Destinations"),
})
local Dispatch=define("Action","Dispatch")

local function build()
    local graph=S.Symbols.catalog()
    local parcel=S.Targets.bind("parcel",Packages)
    local to=S.Targets.bind("to",Destinations,{anchor=parcel})
    local send=S.Targets.command(graph,Dispatch,{
        targets={parcel,to},
        requires={{"dispatcher",a.get(a.actor(),"dispatcher")}},
        apply={a.set(parcel,"location",to),a.set(to,"room",false)},
    })
    local different=a.negate(a.eq(a.var("option"),a.get(a.arg("parcel"),"location")))
    return graph:compile(S.compose({
        fields={{"dispatcher","bool",false},{"parcel","bool",false},
            {"room","bool",false},{"location","ref",3}},
        entities={{id=1,dispatcher=true},{id=2,parcel=true},{id=3,room=true},{id=4,room=true}},
        definitions={
            D.query(Packages.query,"","list",a.lookup("parcel",true)),
            D.query(Destinations.query,"parcel:ref","list",a.filter(a.lookup("room",true),"option",different)),
        },
    },send))
end

return {build=build,action=Dispatch}
