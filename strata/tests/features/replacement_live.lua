-- Redirect a proposed destination and reconsider its applicable bindings and
-- authority. Cycles terminate by binding identity, including declined changes.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local T=require("lua.standard").Timing
local a=require("lua.author")
local profile=T.define{activation=T.Proposal,execution=T.Transform,
    ordering=T.AffectedController,repetition=T.OncePerProposal}
local function open(limit)
    local redirect=T.transform("Redirect",profile,{
        params="initial:ref",initial=a.arg("initial"),result="ref",limit=limit,
        bindings=function(place) return a.lookup("from",place) end,
        chooser=function(place) return a.get(place,"owner") end,
        applies=function(binding) return a.get(binding,"active") end,
        decide=function(binding,place) return a.invoke("Change",binding,place) end,
    })
    local selected,place=a.arg("binding"),a.arg("place")
    return S.open(arg[1],{
        entities={
            {id=1},{id=2},{id=3,owner=1},{id=4,owner=2},
            {id=5,from=3,to=4,active=true},{id=6,from=4,to=3,active=true},{id=7,from=4,to=4,active=true},
            {id=8,from=3,to=3,active=true},
        },
        fields={{"from","ref",1},{"to","ref",1},{"active","bool",false},{"owner","ref",1}},
        definitions={
            redirect,D.command("Travel","",{a.set(a.ref(1),"to",a.invoke("Redirect",a.ref(3)))}),
            D.query("Locked","","bool",a.protected_choice()),
            D.interrupt("Take","",{a.transfer(a.actor())}),
            D.procedure("Change","binding:ref place:ref",{
                a.when(a.eq(selected,a.ref(5)),{a.set(a.ref(8),"active",false)}),
                a.emit("Considered",selected,place),
            },"ref",a.get(selected,"to")),
            D.fact("Considered","binding:ref place:ref"),
        },
    })
end

local function redirect(s)
    assert(s:submit(1,"Travel",{}))
    assert(table.concat(s:pending(1).choices,",")=="5,8" and s:query(1,"Locked",{})==1)
    assert(not s:submit(2,"Take",{}) and s:answer(1,s:pending(1),5))
    s=s:restore(s:save())
    assert(table.concat(s:pending(2).choices,",")=="6,7" and not s:pending(1))
    return s
end
local s=redirect(open(3))
local direct=s:fork()
assert(direct:answer(2,direct:pending(2),6) and #direct:events("Considered")==2)
assert(s:answer(2,s:pending(2),7) and s:get(1,"to")==3)
assert(#s:events("Considered")==3 and not s:pending(1) and not s:pending(2))
assert(s:save()==s:replay():save())
local limited=redirect(open(2))
local before=limited:save()
local ok,why=limited:answer(2,limited:pending(2),7)
assert(not ok and why:find("stabilization budget exhausted",1,true) and limited:save()==before)
assert(limited:answer(2,limited:pending(2),6))

require("tests.support.replacement_members")(arg[1])
