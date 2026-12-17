-- Hold the fact sequence fixed and measure marginal checkpoint bytes for
-- one index. Reading each historical field also carries its own recall cost.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local event,rows=a.var("event"),a.var("rows")
local item=a.event_arg("Credit",event,"item")

local function run(mode,steps)
    return a.when(a.eq(a.arg("mode"),mode),steps)
end

local function project(key,groups)
    return {
        a.index_events("index",rows,"event",{key}),
        a.guard(a.eq(a.count(a.group_heads("index")),groups),"unexpected group count"),
    }
end

local function book(n)
    local entities={}
    for id=1,n do entities[id]={id=id} end
    local steps={
        a.each(a.entities(),"item",{a.emit("Credit",a.var("item"),1)}),
        a.let("rows",a.events_by("Credit","amount",1,a.opening(),a.cursor())),
        a.guard(a.eq(a.count(rows),n),"missing credits"),
        run(1,project(1,1)),
        run(2,project(event,n)),
        run(3,{a.each(rows,"event",{a.discard(item)})}),
        run(4,project(item,n)),
    }
    return {entities=entities,definitions={
        D.fact("Credit","item:ref amount:int"),
        D.command("Go","mode:int",steps),
    }}
end

local function measure(n)
    local base=S.open(arg[1],book(n))
    local function bytes(mode)
        local s=base:fork()
        assert(s:submit(1,"Go",{mode}))
        assert(#s:events("Credit")==n)
        local saved=s:save()
        assert(saved==s:replay():save())
        return #saved
    end
    local baseline=bytes(0)
    local repeated,distinct=bytes(1)-baseline,bytes(2)-baseline
    local reads=bytes(3)-baseline
    local combined=bytes(4)-baseline
    assert(combined==distinct+reads,"unexpected interaction between index storage and recall")
    print(n,baseline,repeated,distinct,reads,combined)
end

print("rows, baseline bytes, extra bytes for one group, distinct groups, reads alone, groups with reads")
for _,n in ipairs({1,128,512}) do measure(n) end
