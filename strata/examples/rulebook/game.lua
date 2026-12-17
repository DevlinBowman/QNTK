-- A small line of Spots demonstrates shared movement rules with independent phase and Ability callers.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local unit,to=a.arg("unit"),a.arg("to")

local function flag(field) return function(who) return a.get(who,field) end end
local concepts={
    R.concept("Player",{where=flag("player")}),
    R.concept("Spot",{where=flag("spot")}),
    R.concept("Permanent",{where=flag("present")}),
    R.concept("Combatant",{extends="Permanent",where=flag("mobile")}),
    R.relation("Enemy",{from="Player",to="Permanent",where=function(origin,subject)
        return a.negate(a.eq(origin,a.get(subject,"control")))
    end}),
}

local function blockers()
    local candidate=a.var("candidate")
    local blocks=a.both(a.invoke("Permanent",candidate),a.negate(a.get(candidate,"tiny")))
    return a.filter(a.lookup("location",to),"candidate",blocks)
end

local params="unit:ref to:ref"
local move=R.action("Move",{
    params=params,
    requires={
        {"subject",concept="Combatant",parameter="unit"},
        {"authority",a.eq(a.get(unit,"control"),a.controller()),parameter="unit"},
        {"destination",concept="Spot",parameter="to"},
        {"adjacent",a.eq(1,a.abs(a.sub(a.get(to,"x"),a.get(a.get(unit,"location"),"x")))),parameter="to"},
        {"navigation",a.negate(a.get(unit,"stun")),parameter="unit"},
        {"occupancy",permission="EnterSpot",parameter="to"},
    },
    apply={
        a.let("origin",a.get(unit,"location")),
        a.invoke("Relocate",unit,to),
    },
    result="event",value=a.publish("Moved",unit,a.var("origin"),to),
})

local operations={
    D.query("Blockers","to:ref","list",blockers()),
    D.procedure("Relocate",params,{a.set(unit,"location",to)}),
    D.fact("Moved","unit:ref origin:ref destination:ref"),
    D.command("Step",params,{
        a.guard(a.negate(a.get(a.actor(),"spent")),"spent"),
        a.let("receipt",a.invoke("Move",unit,to)),
        a.set(a.actor(),"spent",true),
    },"event",a.var("receipt")),
    D.export(D.query("Destination","move:event","ref",a.event_arg("Moved",a.arg("move"),"destination"))),
}

local base=D.compose({
    entities={{id=1,player=true},{id=2,player=true},
        {id=3,present=true,mobile=true,location=5},{id=4,present=true,mobile=true,control=2,location=6},
        {id=5,spot=true,x=1},{id=6,spot=true,x=2},{id=7,spot=true,x=3}},
    fields={{"player","bool",false},{"spot","bool",false},{"present","bool",false},
        {"mobile","bool",false},{"location","ref",5},{"control","ref",1},{"x","int",0},
        {"tiny","bool",false},{"flight","bool",false},{"grounded","bool",false},
        {"stun","bool",false},{"spent","bool",false}},
    definitions=concepts,
},move,R.permission("EnterSpot",params),{definitions=operations})

return R.extend(base,"EnterSpot",{
    Clear={priority=0,where=a.eq(0,a.count(a.invoke("Blockers",to)))},
    Flight={priority=10,where=a.both(a.get(unit,"flight"),a.negate(a.get(unit,"grounded")))},
    Tiny={priority=20,where=a.get(unit,"tiny")},
})
