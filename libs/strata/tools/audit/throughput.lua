-- Time uninterrupted serial execution of 50,000 distinct Abilities. Exclude setup, branch copying
-- and validation from the timed section, then independently verify every result in every run.
local wards=require("tools.audit.support.wards")
local ffi=require("ffi")
ffi.cdef[[
    typedef struct { long seconds; long micros; } strata_time;
    int gettimeofday(strata_time *, void *);
]]
local tv=ffi.new("strata_time[1]")
local function millis()
    assert(ffi.C.gettimeofday(tv,nil)==0)
    return tonumber(tv[0].seconds)*1000+tonumber(tv[0].micros)/1000
end

local function verify(s,inputs,checked)
    assert(s:revision()==inputs)
    assert(s:size()==wards.count*(checked and 6 or 3)+2*inputs)
    for i=1,wards.count do
        assert(s:get(wards.count+i,"ward")==20*(i-1)+1)
    end
end

local function measure(library,group,checked)
    collectgarbage()
    local start=millis()
    local base,names=wards.open(library,group,checked)
    local setup=millis()-start
    local samples,rows={}
    for round=1,5 do
        collectgarbage()
        local s=base:fork()
        local t=millis()
        wards.run(s,names)
        samples[round]=millis()-t
        verify(s,#names,checked)
        rows=s:size()
    end
    table.sort(samples)
    local median=samples[3]
    print(("%s group %d, setup %.1f ms, %d inputs, %d rows, min/median/max %.2f/%.2f/%.2f ms, %.0f/s")
        :format(checked and "checked" or "simple",group,setup,#names,rows,samples[1],median,
            samples[5],1000*wards.count/median))
end

for _,checked in ipairs({false,true}) do
    measure(arg[1],250,checked)
    measure(arg[1],1,checked)
end
