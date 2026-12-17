-- Compare classification, observation and the treatment chain with one
-- unit of work per active station per wave. A separate mode never stabilizes.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local root=a.ref(1)
local busy=S.Condition.define("Busy",{where=function(read)
    return a.both(read("enabled"),a.lt(0,read("load")))
end})
local function step(subject)
    local n=a.get(subject,"load")
    return {
        a.emit("Visit",subject,n),
        a.when(a.negate(a.get(root,"cycle")),{a.set(subject,"load",a.sub(n,1))}),
        a.when(a.get(root,"cycle"),{a.set(subject,"load",a.sub(3,n))}),
    }
end
local drain=S.Settlement.define("Drain",{scope=root,condition=busy,limit=3,treatments={
    {name="Heavy",where=function(id) return a.lt(1,a.get(id,"load")) end,apply=step},
    {name="Light",where=function() return true end,apply=step},
}})
local order={4,2,3}
local roster=a.list(a.ref(4),a.ref(2),a.ref(4),a.ref(3))
local function observe()
    return a.each(a.unique(roster),"id",{busy.observe(a.var("id"),a.var("mark"))})
end
local book=S.compose({
    fields={{"load","int",0},{"enabled","bool",true},{"cycle","bool",false}},
    entities={{id=1},{id=2},{id=3},{id=4}},definitions={
        D.fact("Baseline",""),D.fact("Visit","id:ref load:int"),
        D.command("Setup","x:int y:int z:int active:bool",{
            a.let("mark",a.publish("Baseline")),
            a.set(a.ref(2),"load",a.arg("x")),a.set(a.ref(3),"load",a.arg("y")),
            a.set(a.ref(4),"load",a.arg("z")),a.set(a.ref(3),"enabled",a.arg("active")),observe(),
        }),
        D.command("Run","cycle:bool",{
            a.set(root,"cycle",a.arg("cycle")),a.let("mark",a.publish("Baseline")),
            drain.settle(roster),observe(),a.assign("mark",a.publish("Baseline")),observe(),
        }),
        D.query("Due","","list",drain.due(roster)),
        D.query("Running","","bool",drain.busy()),
        D.fact("Observed","running:bool"),
    },rules={D.rule("after","ObserveVisit","Visit",{a.emit("Observed",drain.busy())})},
},drain)
local base=require("lua.strata").open(arg[1],book)

local function predict(args)
    local due,groups={},{}
    for _,id in ipairs(order) do
        if args[id-1]>0 and (id~=3 or args[4]==1) then due[#due+1]=id end
    end
    for wave=1,3 do
        for index=1,2 do
            local list={}
            for _,id in ipairs(due) do
                local left=args[id-1]-wave+1
                if left>0 and (left>1 and 1 or 2)==index then list[#list+1]=id end
            end
            if #list>0 then groups[#groups+1]={wave=wave,index=index,list=list} end
        end
    end
    return due,groups
end

local function observations(s,due,since,boundary,before)
    local changes=s:events(busy.changed,since)
    C.equal("changed count",#changes,#due)
    for i,event in ipairs(changes) do
        local row=s:inputsAt(event)
        C.equal("observation boundary",row.since,boundary)
        C.equal("changed station",row.subject,due[i])
        C.equal("before",row.before,before)
        C.equal("after",row.after,1-before)
        C.equal("prior truth",s:query(1,"Busy.at",{row.subject,boundary}),before)
        C.equal("recorded truth",s:query(1,"Busy.at",{row.subject,event}),1-before)
    end
end

local function inspection(s,event,groups,rows)
    local report=S.Settlement.inspect(s,"Drain",event)
    C.equal("inspected waves",#report.waves,groups[#groups].wave)
    local index=0
    for wave,classes in ipairs(report.waves) do
        for _,entry in ipairs(classes) do
            index=index+1
            local expected=groups[index]
            C.equal("inspected wave",wave,expected.wave)
            C.equal("inspected class",entry.treatment,expected.index==1 and "Heavy" or "Light")
            C.equal("inspected receipt",entry.event,rows[index])
            C.list("inspected subjects",entry.subjects,expected.list)
        end
    end
    C.equal("inspected treatments",index,#groups)
end

local function history(s,groups,args)
    local rows=s:events("Drain.treated")
    C.equal("treatment count",#rows,#groups,args)
    C.equal("settlement count",#s:events("Drain.settled"),#groups>0 and 1 or 0)
    if #groups==0 then return end
    local receipt,event=C.only(s,"Drain.settled")
    C.equal("wave boundary",receipt.since~=0 and s:position(receipt.since)>=s:position(receipt.start),true)
    C.equal("wave total",receipt.waves,groups[#groups].wave)
    C.equal("last treatment",receipt.last,rows[#rows])
    local visits=s:events("Visit")
    local readings=s:events("Observed")
    C.equal("busy observations",#readings,#visits)
    for _,event in ipairs(readings) do C.equal("running during treatment",s:inputsAt(event).running,1) end
    local count=0
    for i,expected in ipairs(groups) do
        local row=s:inputsAt(rows[i])
        C.equal("treatment predecessor",row.previous,rows[i-1] or 0)
        C.equal("treatment origin",row.start,receipt.start)
        C.equal("treatment wave",row.wave,expected.wave)
        C.equal("treatment class",row.index,expected.index)
        C.list("treated subjects",s:items(row.subjects),expected.list)
        for _,id in ipairs(expected.list) do
            count=count+1
            local visit=s:inputsAt(visits[count])
            C.equal("visit order",visit.id,id)
            C.equal("visit load",visit.load,args[id-1]-expected.wave+1)
        end
    end
    C.equal("visit count",#visits,count)
    inspection(s,event,groups,rows)
end

local function check(args)
    local s=base:fork()
    local due,groups=predict(args)
    assert(s:submit(1,"Setup",args))
    local before,since=s:save(),s:event()
    C.list("initial candidates",s:query_items(1,"Due",{}),due,args)
    observations(s,due,nil,s:events("Baseline")[1],0)
    C.unchanged("inspection",s,before)
    C.command(s,1,"Run",{0})
    s=C.recover(s)
    C.equal("released settlement",s:query(1,"Running",{}),0)
    history(s,groups,args)
    observations(s,due,since,s:events("Baseline")[2],1)
    C.list("stable",s:query_items(1,"Due",{}),{})
    for _,id in ipairs(order) do
        C.equal("remaining load",s:get(id,"load"),id==3 and args[4]==0 and args[2] or 0)
    end
end

for n=0,127 do check({n%4,math.floor(n/4)%4,math.floor(n/16)%4,math.floor(n/64)}) end
local cycle=base:fork()
assert(cycle:submit(1,"Setup",{1,2,1,1}))
local saved=cycle:save()
local probe=cycle:probe(1,{{command="Run",args={1}}})[1]
C.equal("cycle status",probe.status,"invalid")
C.equal("cycle owner",probe.diagnostic.operation,"Drain")
C.equal("cycle diagnostic",probe.diagnostic.message,"stabilization budget exhausted")
C.unchanged("cycle preview",cycle,saved)
local ok,why=cycle:submit(1,"Run",{1})
C.equal("cycle rejected",ok,nil)
C.equal("cycle budget",why,"stabilization budget exhausted")
C.unchanged("cycle rollback",cycle,saved)
C.command(C.recover(cycle),1,"Run",{0})
