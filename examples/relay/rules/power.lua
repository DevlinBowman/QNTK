-- Define the recharge settings once. The editor and the constructor share
-- the validation contract and only the rate becomes an executable literal.
local S = require("lua.standard")
local D = require("lua.standard.definition")
local a = require("lua.author")
local P = S.Parameter
local Power = {capacity=6,prices=S.Options{1,2,3}}
Power.energy = S.Resource.define("Energy",{field="energy",maximum=Power.capacity})
Power.reactor = S.Action "Reactor" {
    start=P.role("setup",P.integer(1,Power.capacity)),
    rate=P.role("argument",P.integer(1,Power.capacity)),
    contract={outputs={start="setup",recharge="contribution"}},
    build=function(use,_,read)
        return {start=use.start,recharge=a.invoke(use.definition,read("rate"))}
    end,
}
local Station = S.Concept "Station" {systems=P.many(Power.reactor.check)}
Power.defaults = {start=3,rate=2}

function Power.install(graph,settings)
    local station = Station "Grid" {systems={Power.reactor(settings or Power.defaults)}}
    local steps = Power.reactor:compose(station,"systems",nil,graph:scope(station),function(part)
        return part.recharge
    end)
    local recharge = D.procedure("Recharge","",steps)
    recharge.declaration = station
    local supply = D.procedure(Power.reactor.symbol,"rate:int",{
        a.discard(Power.energy.change(a.actor(),a.arg("rate"))),
    })
    return recharge,station.systems[1].start,supply
end

return Power
