-- Exercise a separately installed, per-holder exception under denial, expiry and competing sources of permission.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local C=require("lua.standard.content")
local passage=dofile("../../examples/strata/rulebook/passage.lua")
local expansion=dofile("../../examples/strata/rulebook/expansion.lua")
local unit=a.arg("unit")

local function fixture(setup)
    local base=dofile("../../examples/strata/rulebook/game.lua")
    base.entities[4].control=1
    if setup then setup(base.entities) end
    local game=passage(base)
    game=C.install(game,expansion(C.interface(game)))
    local calls={definitions={
        D.command("Grant","unit:ref",{a.invoke("Crossing",unit)}),
        D.command("End","",{a.emit("TurnEnd",a.actor())}),
        D.command("Cast","unit:ref to:ref",{},"event",a.invoke("Advance",unit,a.arg("to"))),
        D.command("Land","",{a.set(a.ref(3),"grounded",true)}),
    }}
    return S.open(arg[1],D.compose(game,calls)),base
end

local function boundaries()
    local s,base=fixture()
    assert(not pcall(R.extend,base,"Move.check.occupancy",{X={priority=1,where=true}}))
    assert(not pcall(R.extend,base,"EnterSpot",{Flight={priority=2,where=true}}))
    assert(not pcall(R.extend,base,"EnterSpot",{Jump={priority=10,where=true}}))
    assert(not C.interface(base).PermitPassage and not C.interface(base)["EnterSpot.use"])
    assert(S.open(arg[1],base):query(1,"Move.allowed",{3,6})==0)
    assert(not s:submit(2,"Grant",{3}) and s:submit(1,"Grant",{3}))
    local saved=s:save()
    assert(s:query(1,"Move.allowed",{3,6})==1)
    assert(not s:submit(2,"Cast",{3,6}) and not s:submit(1,"Cast",{3,7}))
    assert(s:save()==saved)
    assert(s:fork():submit(1,"Cast",{3,6}) and s:save()==saved)
    assert(s:submit(2,"End",{}) and s:query(1,"Move.allowed",{3,6})==1)
    s=s:restore(s:save())
    assert(s:submit(1,"End",{}) and s:query(1,"Move.allowed",{3,6})==0)
    assert(s:replay():save()==s:save())
end

local function blocked(setup,reason)
    local s=fixture(setup)
    assert(s:submit(1,"Grant",{3}))
    local saved=s:save()
    local ok,why=s:submit(1,"Cast",{3,6})
    assert(not ok and why=="Move.check."..reason and s:save()==saved)
end

local function compete(flying)
    local s=fixture(function(e) e[3].flight=flying end)
    assert(s:submit(1,"Grant",{3}))
    assert(s:submit(1,"Cast",{3,6}) and s:submit(1,"Cast",{3,5}))
    assert(s:submit(1,"Land",{}))
    assert(s:query(1,"Move.allowed",{3,6})==(flying and 1 or 0))
    if flying then assert(s:submit(1,"Cast",{3,6})) end
    local selected=0
    for i=1,s:size() do
        local row=s:entry(i)
        if row.name=="EnterSpot.selected" and row.kind=="begin" then
            local source=s:entry(s:position(row.args[1]))
            if source.name=="EnterSpot.grant.Passage" then selected=selected+1 end
        end
    end
    assert(selected==1 and s:replay():save()==s:save())
end

boundaries()
blocked(function(e) e[3].stun=true end,"navigation")
blocked(function(e) e[4].control=2 end,"occupancy")
blocked(function(e) e[8]={id=8,present=true,location=6} end,"occupancy")
compete(true)
compete(false)

-- Two decisions compete for charges from the same pool. A query must predict the same allocation as execution.
local function repeated(uses,grants,expected)
    local game=passage(dofile("../../examples/strata/rulebook/game.lua"))
    game.entities[4].control=1
    local params="unit:ref to:ref"
    local action=R.action("Traverse",{params=params,requires={
        {"first",permission="EnterSpot"},{"second",permission="EnterSpot"},
    },apply={}})
    local commands={definitions={
        D.command("Try",params,{a.invoke("Traverse",unit,a.arg("to"))}),
        D.command("Issue","",{a.discard(a.invoke("Bind",1,a.actor(),a.ref(3),uses,1,0))}),
    }}
    local s=S.open(arg[1],D.compose(game,action,commands))
    for i=1,grants do assert(s:submit(1,"Issue",{})) end
    local saved=s:save()
    assert((s:query(1,"Traverse.allowed",{3,6})==1)==expected and saved==s:save())
    local ok,why=s:submit(1,"Try",{3,6})
    assert((ok~=nil)==expected)
    if expected then
        assert(s:query(1,"Move.allowed",{3,6})==(uses==0 and 1 or 0))
    else
        assert(why=="Traverse.check.second" and saved==s:save())
    end
    assert(s:save()==s:replay():save())
end

repeated(1,1,false)
repeated(1,2,true)
repeated(2,1,true)
repeated(0,1,true)
