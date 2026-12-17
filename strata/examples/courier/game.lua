-- Two actions share a transfer but admit different actors and publish distinct
-- results. Their input bindings also generate the native concept checks.
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local S=require("lua.standard").Symbols
local a=require("lua.author")

local Parcel=S.define("Concept","Parcel")
local Depot=S.define("Concept","Depot")
local Transfer=S.define("Operation","TransferCustody")
local Delivered=S.define("Fact","Delivered")
local Rerouted=S.define("Fact","Rerouted")
local Deliver=S.define("Action","Deliver")
local Reroute=S.define("Action","Reroute")

local function transfer(graph,action,publication,authorized)
    local parcel=S.binding("parcel",Parcel)
    local to=S.binding("to",Depot)
    return graph:action(action,{
        inputs={parcel,to},
        requires={
            {"authority",authorized(parcel)},
            {"capacity",a.lt(0,a.get(to,"room")),parameter="to"},
        },
        apply={a.invoke(Transfer,parcel,to),a.emit(publication,parcel,to)},
    })
end

local function build()
    local graph=S.catalog()
    local delivery=transfer(graph,Deliver,Delivered,function(parcel)
        return a.eq(a.actor(),a.get(parcel,"carrier"))
    end)
    local reroute=transfer(graph,Reroute,Rerouted,function()
        return a.get(a.actor(),"supervisor")
    end)
    local parcel,to=a.arg("parcel"),a.arg("to")
    local params="parcel:ref to:ref"
    local base={
        fields={{"parcel","bool",false},{"depot","bool",false},{"carrier","ref",1},
            {"room","int",0},{"credit","int",0},{"supervisor","bool",false}},
        entities={{id=1},{id=2,supervisor=true},{id=3,parcel=true},{id=4,depot=true,room=1},{id=5,depot=true,room=1}},
        definitions={
            R.concept(Parcel,{where=function(v) return a.get(v,"parcel") end}),
            R.concept(Depot,{where=function(v) return a.get(v,"depot") end}),
            D.procedure(Transfer,params,{
                a.set(parcel,"carrier",to),a.set(to,"room",a.sub(a.get(to,"room"),1)),
            }),
            D.fact(Delivered,params),D.fact(Rerouted,params),
            D.command("Dispatch","parcel:ref",{
                a.let("destination",a.choose("depot",a.actor(),a.lookup("depot",true))),
                a.invoke(Deliver,parcel,a.var("destination")),
            }),
            D.command("Send",params,{a.invoke(Deliver,parcel,to)}),
            D.command("Redirect",params,{a.invoke(Reroute,parcel,to)}),
        },
        rules={D.rule("after","Reward",Delivered,{
            a.set(a.actor(),"credit",a.add(a.get(a.actor(),"credit"),1)),
        })},
    }
    local book=D.compose(base,delivery,reroute)
    book.records=graph:records(book)
    return book
end

return {build=build,Deliver=Deliver,Reroute=Reroute,Transfer=Transfer,Parcel=Parcel,Depot=Depot}
