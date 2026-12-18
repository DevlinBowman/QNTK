-- Alternate attacks and recharges. The defender may spend a private shield
-- during the response window, independently of diverting a shot to an escort.
local S = require("lua.standard")
local D = require("lua.standard.definition")
local a = require("lua.author")
local damage = require("rules.damage")
local Power = require("rules.power")
local energy = Power.energy
local shields = S.Resource.define("Shields",{field="shields",initial=1,visibility="self"})
local board,actor = a.ref(1),a.actor()
local target,cost = a.arg("target"),a.arg("cost")
local defender = a.get(actor,"enemy")
local escort = a.get(defender,"escort")
local function live(who) return a.lt(0,a.get(who,"hp")) end
local function turn()
    return a.guard(a.both(a.eq(actor,a.get(board,"turn")),a.both(live(actor),live(defender))),"inactive")
end
local function handoff() return a.set(board,"turn",defender) end

local function fire()
    local canDivert = a.both(a.eq(target,defender),live(escort))
    return D.command("Fire","target:ref cost:int",{
        turn(),
        a.guard(a.both(live(target),a.either(a.eq(target,defender),a.eq(target,escort))),"enemy only"),
        a.guard(Power.prices:test(cost),"invalid price"),
        energy.spend(actor,cost),
        a.set(board,"responding",defender),
        a.set(board,"aim",target),
        a.set(board,"power",cost),
        a.let("options",1),
        a.when(canDivert,{a.assign("options",2)}),
        a.may("answer",a.prompt("defend",defender,1,a.var("options")),{
            a.when(a.eq(a.var("answer"),1),{a.set(target,"armor",a.add(a.get(target,"armor"),1))}),
            a.when(a.eq(a.var("answer"),2),{a.set(defender,"divert",true)}),
        }),
        a.invoke("Strike",target,cost),
        a.set(target,"armor",0),a.set(escort,"armor",0),a.set(defender,"divert",false),
        a.set(board,"power",0),handoff(),
    })
end

local function responses()
    local guardian = a.get(board,"responding")
    return D.interrupt("Shield","",{
        a.guard(a.both(a.eq(actor,guardian),a.lt(0,a.get(board,"power"))),"no incoming fire"),
        shields.spend(actor,1),
        a.set(actor,"armor",1),a.set(a.get(actor,"escort"),"armor",1),
    })
end

local function reward()
    return D.export(D.procedure("Reward","unit:ref cause:event",{
        a.let("gain",energy.change(actor,1)),
        a.emit("Bounty",a.arg("unit"),a.arg("cause"),a.var("gain")),
    }))
end

local function position(start)
    return {
        {id=1,enemy=2,escort=3,energy=start},{id=2,enemy=1,escort=4,energy=start},
        {id=3,hp=2},{id=4,hp=2},
    }
end

return function(settings)
    local graph = S.Symbols.catalog()
    local recharge,start,supply = Power.install(graph,settings)
    local base = S.compose({
        fields={{"turn","ref",1},{"enemy","ref",1},{"escort","ref",1},{"armor","int",0},
            {"responding","ref",1},{"aim","ref",1},{"power","int",0},{"divert","bool",false}},
        entities=position(start),
        definitions={
            recharge,supply,reward(),D.fact("Bounty","unit:ref cause:event gain:int"),fire(),responses(),
            D.command("Charge","",{turn(),a.guard(a.lt(energy.value(actor),Power.capacity),"full"),
                a.invoke("Recharge"),handoff()}),
        },
    },energy,shields)
    local unit = a.arg("unit")
    local book = damage(base,{escort={priority=1,where=a.get(unit,"divert"),value=a.get(unit,"escort")}})
    return graph:compile(require("rules.strike").install(book))
end
