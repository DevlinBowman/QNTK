-- Exercise a copyable shipment without any game-specific adapter. The
-- current controller can choose a new depot without paying again.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local define=S.Symbols.define
local T=S.Timing
local depot=define("Concept","Depot")
local depots=define("Query","Depots",{result=depot})
local jobs=S.Pending.domain(define("Concept","Job",{identity="event"}),{binding="Filed",key="route"})
local profile=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.Stable}

local function book()
    local pick=S.Selection.filter("ShipTo",depots)
    local plan=S.Targets.define{
        targets={S.Targets.bind("to",pick)},
        captures={{name="paid",type="event",value=a.anchor()},
            {name="chosen",type="event",value=a.anchor(),onReselect=true}},
    }
    local redirect=S.Selection.Retarget.define("Redirect",{
        key=function() return 1 end,
        authorized=function(_,item) return a.eq(a.actor(),a.owner_at(item)) end,
        entries={{key=1,proc="Ship",plan=plan}},
    })
    local copies=T.copies("Duplicate",{controller=a.actor(),domain=jobs.contract})
    local function file(work) return {a.emit("Filed",work,1)} end
    assert(not pcall(copies.add,copies,0,"Ship",profile,{}))
    copies:add(1,"Ship",profile,{plan=plan,committed=file})
    local _,_,params=plan:resolution()
    return S.compose({entities={{id=1},{id=2},{id=3},{id=4}},definitions={
        D.query("Available","","bool",plan:available{controller=a.actor()}),
        D.command("Change","work:event to:ref",{
            a.invoke("Redirect",plan:read(a.arg("work")),a.ref(3),a.arg("to")),
        }),
        D.fact("Filed","work:event route:int"),
        D.procedure("Ship",params,{}),
        D.query(depots,"","list",a.list(a.ref(3),a.ref(4))),
        D.command("File","",{
            a.let("job",a.enqueue(a.actor(),"Ship",a.list(a.ref(3)),a.anchor(),a.anchor())),
            a.emit("Filed",a.var("job"),1),
        },"event",a.var("job")),
        D.command("Copy","work:event reselect:bool",{copies:invoke(a.arg("work"),a.arg("reselect"))}),
        D.command("Cancel","",{a.cancel()}),
    }},pick:build(),jobs.contract:build(),copies.book,redirect,{records={Shipment={Ship=plan:describe({})}}})
end

return function(lib)
    local s=require("lua.strata").open(lib,book())
    local original=assert(s:submit(1,"File",{}))
    local branch=s:fork()
    assert(branch:query(1,"Available",{})==1)
    local before=branch:save()
    assert(not branch:submit(2,"Change",{original,4}))
    assert(not branch:submit(1,"Change",{original,1}) and branch:save()==before)
    assert(branch:submit(1,"Change",{original,4}))
    local function inspect(session)
        local schema=session:record("Shipment","Ship")
        local rows=S.Targets.inspect(session,schema,session:work(original),function(id,label)
            return {id=id,label=label}
        end)
        assert(#rows==1 and rows[1].label=="to")
        return rows[1].id
    end
    assert(inspect(s)==3 and inspect(branch:restore(branch:save()))==4)
    assert(branch:replay():save()==branch:save())
    local cancelled=s:fork()
    assert(cancelled:submit(1,"Cancel",{}))
    local before=cancelled:save()
    assert(not cancelled:submit(2,"Copy",{original,0}) and cancelled:save()==before)
    assert(s:submit(2,"Copy",{original,0}))
    local kept=s:inputsAt(s:events("JobCopied")[1],"JobCopied")
    assert(kept.original==original and kept.controller==2 and not s:pending(2))
    assert(s:submit(1,"Copy",{kept.copy,1}))
    local work=s:pending(1).work
    assert(s:query(1,"JobCopiedFrom",{work})==kept.copy)
    before=s:save()
    assert(not s:answer(2,s:pending(1),4) and s:save()==before)
    s=s:restore(before)
    assert(s:answer(1,s:pending(1),4))
    local first,second,third=s:work(original).args,s:work(kept.copy).args,s:work(work).args
    assert(s:items(first[1])[1]==3 and s:items(second[1])[1]==3 and s:items(third[1])[1]==4)
    assert(first[2]==second[2] and first[2]==third[2])
    assert(first[3]==second[3] and second[3]~=third[3])
    assert(#s:events("Filed")==3 and s:save()==s:replay():save())
end
