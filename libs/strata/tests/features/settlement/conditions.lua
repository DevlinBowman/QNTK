-- A safety trip observes the original overload before mandatory cooling.
-- A second sensor heated by the same commit must join the next wave.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")
local root,one,two=a.ref(1),a.ref(2),a.ref(3)
local defs=S.Definitions()
local reading=defs:field("reading","int",0)
local enabled=defs:field("enabled","bool",true)
local hot=S.Condition.define("Hot",{where=function(read)
    return a.and_then(read(enabled),a.lt(5,read(reading)))
end})
local function cool(item)
    return {a.set(item,reading,0),a.emit("Cooled",item)}
end
local function library(limit)
    return S.Settlement.define("Cool",{
        scope=root,condition=hot,limit=limit,on={hot},
        treatments={{name="Reset",where=function() return true end,apply=cool}},
    })
end

local function sensors(limit)
    local settle=library(limit)
    local function batch()
        return settle.batch{
            subjects=a.list(one),
            commit={a.set(one,reading,7),a.set(two,reading,8)},
            apply=function(due)
                return {a.guard(a.eq(due,a.list(one)),"unexpected first group"),a.set(one,reading,0)}
            end,
            publish=function() return {a.emit("Cooled",one)} end,
        }
    end
    local before=a.arg("since")
    local book=S.compose({
        entities={{id=1},{id=2},{id=3}},
        definitions={
            D.fact("Cooled","subject:ref"),
            D.command("Inspect","",{hot.observe(one,a.anchor())}),
            D.command("Heat","",{a.set(one,reading,8),hot.observe(one,a.anchor())}),
            D.command("Batch","",{batch()}),
            D.command("Warm","",{a.set(one,reading,9),a.set(two,reading,7)}),
            D.command("Disable","",{a.set(one,enabled,false),hot.observe(one,a.anchor())}),
            D.command("Settle","",{settle.settle(a.list(two,one))}),
            D.query("Due","","list",settle.due(a.list(two,one,two))),
            D.query("Matching","","list",hot.matching(a.list(two,one))),
            D.query("WasHot","since:event","bool",hot.at(a.id(one),before)),
        },
    },defs:library(),settle)
    return book,settle
end

local function game(limit)
    local book=sensors(limit)
    return engine.open(arg[1],book)
end

local accepted,err=pcall(S.Condition.define,"Mixed",{where=function(read)
    return a.both(read(enabled),a.invoke("Other",one))
end})
assert(not accepted and err:find("subject-local",1,true))

local s=game(4)
local r=s:record("Settlement","Cool")
assert(r.condition=="Hot" and #r.watch==2)
assert(s:submit(1,"Inspect",{}) and #s:events(hot.changed)==0)
assert(s:submit(1,"Heat",{}) and s:query(1,"Hot",{2})==0)
local event=s:events(hot.changed)[1]
local row=s:inputs(s:entry(s:position(event)))
assert(row.subject==2 and row.before==0 and row.after==1)
assert(s:query(1,"WasHot",{row.since})==0 and s:query(1,"WasHot",{event})==1)
assert(s:submit(1,"Warm",{}))
local saved=s:save()
assert(table.concat(s:query_items(1,"Due",{}),",")=="3,2")
assert(table.concat(s:query_items(1,"Matching",{}),",")=="3,2" and saved==s:save())
assert(s:submit(1,"Disable",{}) and #s:events(hot.changed)==2)
assert(s:submit(1,"Settle",{}) and s:get(2,"reading")==9 and s:get(3,"reading")==0)
assert(s:save()==s:replay():save())

local b=game(2)
assert(b:submit(1,"Batch",{}) and b:get(3,"reading")==0)
local report=S.Settlement.inspect(b,"Cool",b:events(r.settled)[1])
assert(#report.waves==2 and report.waves[1][1].subjects[1]==2 and report.waves[2][1].subjects[1]==3)
assert(b:save()==b:replay():save())
local short=game(1)
local original=short:save()
local ok,result,reason=pcall(function() return short:submit(1,"Batch",{}) end)
assert((not ok or not result) and tostring(reason or result):find("stabilization budget exhausted",1,true))
assert(short:save()==original)

-- The first sensor appears to win until the second wave earns its point.
local book,settle=sensors(2)
local clock=S.Time.clock{name="Route",subject=root,field="stage",initial="idle",stages={
    {name="idle"},{name="race",from={"idle"}},{name="done",from={"race"}},
}}
local victory=S.Prefabs.scoreVictory("Contest",{
    players=a.list(one,two),score="points",threshold=1,on=settle,
})
local race=S.compose(book,clock,{
    fields={{"points","int",0}},
    rules={D.rule("after","Award","Cooled",{a.set(a.arg("subject"),"points",1)})},
})
local match=engine.open(arg[1],S.Match.install(race,"Race",{
    scope=root,clock="Route",terminal="done",result=victory,open={a.invoke("Route.enter.race")},
}))
assert(match:submit(1,"Race.start",{}) and match:submit(1,"Batch",{}))
local decision=S.Match.inspectResult(match,"Race")
assert(decision.status=="adjudication" and table.concat(decision.qualified,",")=="2,3")
assert(match:position(decision.event)>match:position(match:events(settle.settled)[1]))
assert(match:save()==match:replay():save())
