-- Measure source lookup independently from the cost of removing buried work.
-- Every timed query starts with an empty result cache and the same two matches.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local book={entities={{id=1},{id=2},{id=3}},definitions={
    D.procedure("Job","",{}),
    D.command("Seed","",{a.queue(a.ref(1),"Job"),a.link(a.ref(2)),a.copy()}),
    D.command("Grow","",{a.times(5000,{a.queue(a.ref(1),"Job"),a.link(a.ref(3))})}),
    D.query("Depth","","int",a.queued()),
    D.query("Matches","source:ref","event_list",a.linked_work(a.list(a.arg("source")))),
}}
local s=S.open(assert(arg[1]),book)
assert(s:submit(1,"Seed",{}))
local pair=s:query_items(1,"Matches",{2})
assert(#pair==2 and pair[1]~=pair[2])

local function sample()
    local start=os.clock()
    for i=1,1000 do
        s:clear_lookups()
        local found=s:query_items(1,"Matches",{2})
        assert(#found==2 and found[1]==pair[1] and found[2]==pair[2])
    end
    local elapsed=os.clock()-start
    assert(s:lookup_stats().evaluated==1)
    return elapsed*1000
end

local function measure()
    local samples={}
    for i=1,7 do samples[i]=sample() end
    table.sort(samples)
    print(("pending %d, median %.2f us per uncached lookup"):format(s:query(1,"Depth",{}),samples[4]))
end

measure()
for i=1,10 do assert(s:submit(1,"Grow",{})) end
assert(s:query(1,"Depth",{})==50002)
measure()
