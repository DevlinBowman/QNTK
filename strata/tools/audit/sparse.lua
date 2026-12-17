-- Exercise a million addressable cells, 100,000 live entities and 50,000 independently invoked
-- Ability definitions. Each Ability establishes one active restriction, indexed by its affected cell.
local wards=require("tools.audit.support.wards")
local count=wards.count

local function proposals(n)
    local rows={}
    for i=1,n do
        local offset=(i-1)%4
        local bucket=((i-1)*7919)%count
        rows[i]={command="Travel",args={bucket*20+offset}}
    end
    return rows
end

local function measure(s,rows,cold)
    local samples={}
    for run=1,21 do
        if cold then s:clear_lookups() end
        local start=os.clock()
        local mask=s:viability(1,rows,200)
        samples[run]=(os.clock()-start)*1000
        for i=1,#rows do assert(mask[i]==((i-1)%4>=2) and not mask.invalid[i]) end
    end
    table.sort(samples)
    return samples[11],samples[20]
end

local function report(s,n)
    local rows=proposals(n)
    local median,p95=measure(s,rows,true)
    local warm,tail=measure(s,rows,false)
    local detail=s:probe(1,rows,200)
    local stats=s:lookup_stats()
    assert(detail[1].reason=="occupied" and detail[2].reason=="protected")
    assert(stats.evaluated==n and stats.reused==22*n and stats.retained==n)
    print(("%d proposals, cold median/p95 %.4f/%.4f ms, warm %.4f/%.4f ms, %d reused")
        :format(n,median,p95,warm,tail,stats.reused))
end

local start=os.clock()
local s,names=wards.open(arg[1],250,false)
wards.run(s,names)
print(("Setup + 50,000 activations %.3f s, %d journal rows"):format(os.clock()-start,s:size()))
collectgarbage()
report(s,24)
report(s,1024)
assert(s:submit(1,"Travel",{999999}))
assert(s:probe(1,{{command="Travel",args={999999}}})[1].reason=="occupied")
assert(s:lookup_stats().evaluated==1)
