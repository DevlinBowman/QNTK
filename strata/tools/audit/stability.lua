-- Validate the benchmark outside timing. Compare every binding, index decisions and complete saved bytes
-- after an uninterrupted run, restoration, replay and a failed action on the same branch.
local wards=require("tools.audit.support.wards")

local function verify_chain(s,position,name)
    local c=s:context(s:event(position))
    local first=s:entry(s:position(c.chain))
    local last=s:entry(s:position(c.chain_finish))
    assert(first.name==name and first.kind=="begin" and last.name==name and last.kind=="finish")
    assert(last.parent==s:position(c.chain))
end

local function verify(s,bytes,checked)
    verify_chain(s,2,"Ward.1")
    verify_chain(s,s:size()-(checked and 1 or 2),"Ward."..wards.count)
    assert(s:lookup_stats().retained==0)
    for i=1,wards.count do assert(s:get(wards.count+i,"ward")==20*(i-1)+1) end
    local proposals={}
    for _,i in ipairs({1,125,250,251,12500,25000,49999,50000}) do
        for offset=0,2 do
            proposals[#proposals+1]={command="Travel",args={20*(i-1)+offset}}
        end
    end
    for i,result in ipairs(s:probe(1,proposals)) do
        if i%3==1 then assert(result.reason=="occupied")
        elseif i%3==2 then assert(result.reason=="protected")
        else assert(result.ok) end
    end
    local revision=s:revision()
    local result,why=s:submit(1,"Travel",{1})
    assert(not result and why=="protected" and s:revision()==revision)
    assert(s:save()==bytes)
end

local function check(group,checked)
    collectgarbage()
    local s,names=wards.open(arg[1],group,checked)
    collectgarbage()
    wards.run(s,names)
    assert(s:revision()==#names)
    local bytes=s:save()
    verify(s,bytes,checked)
    verify(s:restore(bytes),bytes,checked)
    collectgarbage()
    verify(s:replay(),bytes,checked)
    print(("%s, %d inputs, %d rows, %d bytes, all values and snapshots match")
        :format(checked and "checked" or "simple",#names,s:size(),#bytes))
end

if arg[2] then
    check(tonumber(arg[2]),true)
else
    for _,checked in ipairs({false,true}) do
        check(250,checked)
        check(1,checked)
    end
end
