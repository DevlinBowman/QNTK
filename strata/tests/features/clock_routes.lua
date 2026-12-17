-- A dispatch can require inspection, then a second review inside inspection.
-- Both routes must retain their own destination and authority across input.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Engine=require("lua.strata")
local desk=a.ref(3)
local function read(key) return a.get(desk,key) end

local function itinerary()
    return {name="Route",subject=desk,field="stage",sequence=true,stages={
        {name="idle"},
        {name="dispatch",released={branches={
            {label="fragile",when=read("fragile"),to="inspect",cause=a.history("Marked"),
                defer={at="report",to="pack"}},
            {label="routine",to="pack"},
        }}},
        {scope="inspection",stages={
            {name="inspect",automatic={branches={
                {when=read("review"),to="review",defer={at="review",to="report"}},
                {to="report"},
            }}},
            {name="review",released={resume=true,before={
                a.discard(a.prompt("Approve",a.ref(2),1,1)),
            }}},
            {name="report",from={"inspect","review"},released={resume=true}},
        }},
        {name="pack",from={"dispatch","report"},automatic={to="done"}},
        {name="done",from={"pack","inspection"}},
    }}
end

local clock=S.Time.clock(itinerary())
local enter=clock.enter
local function book()
    local game=S.compose({
        entities={{id=1},{id=2},{id=3}},fields={{"fragile","bool",false},{"review","bool",false}},
        definitions={
            D.fact("Marked",""),
            D.query("NextReview","","int",clock.destination("review",-1)),
            D.query("NextDispatch","","int",clock.destination("dispatch",-1)),
            D.command("Mark","both:bool",{
                a.set(desk,"fragile",true),a.set(desk,"review",a.arg("both")),a.emit("Marked"),
            }),
            D.command("Release","",{
                a.guard(a.eq(a.actor(),a.ref(1)),"wrong dispatcher"),a.invoke("Run.release"),
            }),
            D.command("Abort","",{enter("done")}),
            D.command("Rollback","",{a.invoke("Run.release"),a.guard(false,"rollback")}),
            D.command("Jump","",{enter("report")}),
            D.interrupt("Unmark","",{a.set(desk,"fragile",false),a.set(desk,"review",false)}),
            D.interrupt("Steal","",{enter("done")}),
        },
    },clock)
    return S.Match.install(game,"Run",{clock=clock,terminal="done",open={enter("dispatch")}})
end
local s=Engine.open(arg[1],book())
assert(s:submit(1,"Run.start",{}))
local function status() return S.Match.inspect(s,1,"Run") end
local function choice(event) return S.Time.choice(s,1,"Route",event) end
local function preview() return S.Time.preview(s,1,"Route") end
local start=status().boundary
assert(s:query(1,"NextReview",{})==-1 and s:query(1,"NextDispatch",{})==clock.code("pack"))
assert(preview().label=="routine" and not preview().defer)
local ordinary=s:fork()
assert(ordinary:submit(1,"Release",{}) and S.Match.inspect(ordinary,1,"Run").state=="complete")
assert(s:submit(1,"Mark",{true}))
local saved=s:save()
assert(preview().cause==s:events("Marked")[1] and preview().defer.to=="pack")
assert(s:probe(1,{{command="Release"}})[1].ok and saved==s:save())
assert(not s:submit(2,"Release",{}) and not s:submit(1,"Rollback",{}) and saved==s:save())
assert(s:submit(1,"Release",{}) and status().stage=="review")
assert(s:query(1,"NextReview",{})==clock.code("report"))
local outer=choice(start)
assert(outer.label=="fragile" and outer.cause==s:events("Marked")[1])
assert(outer.deferred.to=="pack" and outer.deferred.at=="report")
local inner=choice(s:events("Route.inspect.beginning")[1])
assert(inner.deferred.parent==outer.deferred.event and inner.deferred.to=="report")
assert(status().deferred.event==inner.deferred.event)
local abandoned=s:fork()
assert(abandoned:submit(1,"Abort",{}) and not S.Match.inspect(abandoned,1,"Run").deferred)
local record=abandoned:events("Route.abandoned")[1]
assert(abandoned:entry(abandoned:position(record)).args[1]==inner.deferred.event)
local wrong=s:fork()
assert(wrong:submit(1,"Jump",{}))
local before=wrong:save()
assert(not wrong:submit(1,"Release",{}) and before==wrong:save())
local review=status().boundary
assert(preview().resumed==inner.deferred.event and preview().to=="report")
assert(s:submit(1,"Release",{}) and s:pending(2).name=="Approve")
assert(s:query(1,"NextReview",{})==-1)
assert(not preview() and not s:submit(1,"Steal",{}) and s:submit(1,"Unmark",{}))
s=s:restore(s:save())
assert(s:answer(2,s:pending(2),1))
assert(choice(review).resumed==inner.deferred.event and status().stage=="report")
assert(status().deferred.event==outer.deferred.event)
local report=status().boundary
assert(preview().resumed==outer.deferred.event and preview().to=="pack")
assert(s:submit(1,"Release",{}) and status().state=="complete")
assert(choice(report).resumed==outer.deferred.event and choice(report).to=="pack")
assert(not status().deferred and #s:events("Route.pack.beginning")==1)
assert(s:save()==s:replay():save())

local function invalid(change)
    local spec=itinerary()
    change(spec.stages[2].released.branches[1],spec.stages[3].stages)
    assert(not pcall(S.Time.clock,spec))
end
invalid(function(b) b.defer.to="review" end)
invalid(function(b) b.defer.at="unknown" end)
invalid(function(b) b.resume=true end)
invalid(function(_,stages) stages[3].released={to="pack"} end)
invalid(function(_,stages) stages[2].manual={resume=true} end)
