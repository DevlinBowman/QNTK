-- Measure a cold existence check against enumeration as the matching bucket
-- grows. The largest bucket deliberately exceeds the native list limit.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local value=a.arg("value")

local function open(size)
    local entities={}
    for i=1,size do entities[i]={id=i} end
    return S.open(assert(arg[1]),{entities=entities,fields={{"category","int",0}},definitions={
        D.query("Any","value:int","bool",a.has_value("category",value)),
        D.query("Enumerate","value:int","bool",a.lt(0,a.count(a.lookup("category",value)))),
    }})
end

local function median(session,query,key,n)
    local samples={}
    local expected=key==0 and 1 or 0
    for round=1,7 do
        local start=os.clock()
        for i=1,n do
            session:clear_lookups()
            assert(session:query(1,query,{key})==expected)
        end
        samples[round]=(os.clock()-start)*1e6/n
        assert(session:lookup_stats().evaluated==1)
    end
    table.sort(samples)
    return samples[4]
end

for _,size in ipairs({1,50000,100000}) do
    local s=open(size)
    local hit=median(s,"Any",0,1000)
    local miss=median(s,"Any",1,1000)
    local enumerate="over list limit"
    if size<=65536 then enumerate=("%.3f"):format(median(s,"Enumerate",0,25)) end
    print(("%d entities, median us per cold query: present %.3f, absent %.3f, enumeration %s")
        :format(size,hit,miss,enumerate))
end
