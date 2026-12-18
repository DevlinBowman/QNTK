-- Check inherited movement rules across two entry paths and keep independent expansions inside their public API.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.content")
local expansion=dofile("../../examples/strata/rulebook/expansion.lua")

local function fixture()
    local game=dofile("../../examples/strata/rulebook/game.lua")
    local rules={definitions={
        D.command("Cast","unit:ref to:ref",{},"event",a.invoke("Advance",a.arg("unit"),a.arg("to"))),
        D.command("Respond","prior:event",{},"event",a.invoke("Follow",a.ref(4),a.arg("prior"),a.ref(3))),
        D.command("Plan","",{a.queue(a.actor(),"Advance",a.ref(3),a.ref(6))}),
        D.command("Resolve","",{a.resolve()}),
    }}
    return D.compose(C.install(game,expansion(C.interface(game))),rules)
end

local function check_policies()
    for mask=0,63 do
        local function bit(n) return math.floor(mask/2^n)%2==1 end
        local spec=fixture()
        local mover,occupant=spec.entities[3],spec.entities[4]
        mover.flight,mover.grounded,mover.tiny,mover.stun=bit(0),bit(1),bit(2),bit(3)
        occupant.present,occupant.tiny=bit(4),bit(5)
        local expected=not occupant.present or occupant.tiny or mover.tiny or (mover.flight and not mover.grounded)
        expected=expected and not mover.stun
        local s=S.open(arg[1],spec)
        assert((s:query(1,"Move.allowed",{3,6})==1)==expected)
        for _,lane in ipairs({"Step","Cast"}) do
            local trial=s:fork()
            local event,why=trial:submit(1,lane,{3,6})
            assert((event~=nil)==expected)
            if expected then
                assert(trial:query(1,"Destination",{event})==6 and trial:get(3,"location")==6)
                assert(trial:get(1,"spent")==(lane=="Step" and 1 or 0))
            else
                assert(why==(mover.stun and "Move.check.navigation" or "Move.check.occupancy"))
                assert(trial:save()==s:save())
            end
            assert(trial:save()==trial:replay():save())
        end
    end
end

local function check_boundaries()
    local game=fixture()
    local api=C.interface(game)
    local previous=""
    for _,def in ipairs(C.describe(game)) do
        assert(api[def.name] and previous<def.name and not def.body)
        if def.name=="Move" then
            assert(def.params=="unit:ref to:ref" and def.result=="event" and def.kind=="procedure")
        end
        previous=def.name
    end
    assert(api.Move and not api.Relocate and not api["Move.check.subject"])
    assert(not pcall(api.Move,{unit=a.ref(3)}) and not pcall(api.Move,{unit=a.ref(3),to=a.ref(6),force=true}))
    assert(not pcall(C.install,game,{D.command("Forged","",{})}))
    local function reject(step,reason)
        local spec=C.install(game,{D.ability("Cheat","",{step})})
        local ok,why=pcall(S.open,arg[1],spec)
        assert(not ok and why:find(reason,1,true),tostring(why))
    end
    reject(a.set(a.controller(),"location",a.controller()),"cannot use set")
    reject(a.discard(a.get(a.controller(),"location")),"cannot use get")
    reject(a.discard(a.lookup("control",a.controller())),"cannot use lookup")
    reject(a.emit("Moved",a.controller(),a.controller(),a.controller()),"cannot use emit")
    reject(a.discard(a.publish("Moved",a.controller(),a.controller(),a.controller())),"cannot use publish")
    reject(a.invoke("Relocate",a.controller(),a.controller()),"private operation")
    reject(a.queue(a.controller(),"Relocate",a.controller(),a.controller()),"cannot use queue")
    reject(a.invoke("Cast",a.controller(),a.controller()),"private operation")
    local s=S.open(arg[1],game)
    assert(not s:submit(1,"Advance",{3,6}) and not s:submit(2,"Cast",{3,6}))
    assert(s:query(1,"Enemy",{1,4})==1 and s:query(1,"Enemy",{1,7})==0)
    assert(s:query(1,"Enemy",{3,4})==0 and s:query(1,"Combatant",{5})==0)
end

local function check_receipts()
    local game=fixture()
    game.entities[4].location=7
    table.insert(game.rules,D.rule("after","Echo","Moved",{
        a.when(a.both(a.eq(a.arg("unit"),a.ref(3)),a.eq(a.arg("destination"),a.ref(6))),{
            a.discard(a.invoke("Move",a.arg("unit"),a.ref(5))),
        }),
    }))
    local s=S.open(arg[1],game)
    local move=assert(s:submit(1,"Cast",{3,6}))
    assert(s:get(3,"location")==5 and s:query(1,"Destination",{move})==6)
    assert(s:entry(s:position(move)).name=="Moved")
    local scope=s:context(move)
    assert(s:entry(s:position(scope.action)).name=="Move" and scope.publication==0)
    assert(s:entry(s:position(scope.chain)).name=="Advance")
    assert(s:entry(s:position(scope.action_finish)).after==move)
    local nested=0
    for pos=s:position(move)+1,s:size() do
        local row=s:entry(pos)
        if row.kind=="fact" and row.name=="Moved" then nested=s:event(pos) end
    end
    local echo=s:context(nested)
    assert(echo.chain==scope.chain and echo.action~=scope.action and echo.action~=0)
    local nextMove=assert(s:submit(2,"Respond",{move}))
    assert(s:context(nextMove).chain~=scope.chain)
    assert(s:query(2,"Destination",{nextMove})==6 and nextMove~=move)
    assert(s:replay():save()==s:save())
end

local function check_redirect()
    local game=fixture()
    game.entities[4].location=7
    table.insert(game.rules,D.rule("before","Redirect","Move",{a.amend("to",a.ref(7))}))
    local s=S.open(arg[1],game)
    assert(s:query(1,"Move.allowed",{3,6})==1)
    local before=s:save()
    local ok,why=s:submit(1,"Cast",{3,6})
    assert(not ok and why=="Move.check.adjacent" and before==s:save())
end

local function check_queue()
    local game=fixture()
    game.entities[3].flight=true
    local s=S.open(arg[1],game)
    assert(s:submit(1,"Plan",{}))
    s=s:restore(s:save())
    assert(s:submit(2,"Resolve",{}) and s:get(3,"location")==6)
    assert(s:replay():save()==s:save())
end

check_policies()
check_boundaries()
check_receipts()
check_redirect()
check_queue()
