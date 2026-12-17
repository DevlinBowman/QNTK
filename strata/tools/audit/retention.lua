-- Measure retained evidence as a match grows. Keep action count and facts identical when
-- comparing a streamed count with an index built over each action's own contributions.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local lib=assert(arg[1],"expected Strata library")
local indexed=arg[2]=="index"
assert(indexed or arg[2]=="count","choose count or index")
local width=8
local cap=64*1024*1024
local function steps()
    local rows=a.events_by("Point","who",a.actor(),a.anchor(),a.cursor())
    local body={a.times(width,{a.emit("Point",a.actor())})}
    local total=a.count_by("Point","who",a.actor(),a.anchor())
    if indexed then
        body[#body+1]=a.index_events("byEvent",rows,"point",{a.var("point")})
        total=a.count(a.group_heads("byEvent"))
    end
    body[#body+1]=a.guard(a.eq(total,width),"missing points")
    body[#body+1]=a.set(a.actor(),"score",a.add(a.get(a.actor(),"score"),total))
    return body
end
local s=S.open(lib,{entities={{id=1}},fields={{"score","int",0}},definitions={
    D.fact("Point","who:ref"),D.command("Play","",steps()),
    D.query("Score","","int",a.get(a.actor(),"score")),
}})
local function timed(f)
    local start=os.clock()
    local value=f()
    return value,(os.clock()-start)*1000
end
local function inspect(n,elapsed)
    local bytes,save=timed(function() return s:save() end)
    local fork,branch=timed(function() return s:fork() end)
    assert(fork:submit(1,"Play",{}) and s:revision()==n)
    local restored,restore=timed(function() return s:restore(bytes) end)
    assert(restored:save()==bytes and restored:query(1,"Score",{})==n*width)
    local replayed,replay=timed(function() return s:replay() end)
    assert(replayed:save()==bytes and s:save()==bytes)
    print(("%d,%d,%d,%.2f,%.3f,%.3f,%.3f,%.3f,%.3f"):format(
        n,s:size(),#bytes,100*#bytes/cap,elapsed,save,branch,restore,replay))
end
local n=0
print("actions,rows,bytes,buffer_percent,batch_ms,save_ms,fork_ms,restore_ms,replay_ms")
for _,target in ipairs({100,1000,5000,10000,20000,40000}) do
    if tonumber(arg[3]) and target>tonumber(arg[3]) then break end
    collectgarbage()
    local _,elapsed=timed(function()
        for i=n+1,target do assert(s:submit(1,"Play",{})) end
    end)
    n=target
    inspect(n,elapsed)
    io.flush()
    if arg[3]=="--check" and n==100 then break end
end
