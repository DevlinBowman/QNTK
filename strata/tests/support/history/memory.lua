-- Sample live native allocations and resident pages in this benchmark process, outside timed intervals.
local ffi=require("ffi")
if jit.os~="OSX" then return function() return 0,0,collectgarbage("count")*1024 end end
ffi.cdef[[
typedef struct { unsigned blocks_in_use; size_t size_in_use, max_size_in_use, size_allocated; } strata_malloc_stats;
void malloc_zone_statistics(void *,strata_malloc_stats *);
extern unsigned int mach_task_self_;
int task_info(unsigned int,unsigned int,void *,unsigned int *);
]]
local stats=ffi.new("strata_malloc_stats[1]")
local info,count=ffi.new("uint64_t[64]"),ffi.new("unsigned int[1]")
return function()
    collectgarbage()
    collectgarbage()
    ffi.C.malloc_zone_statistics(nil,stats)
    count[0]=128
    -- MACH_TASK_BASIC_INFO starts with virtual_size and resident_size.
    assert(ffi.C.task_info(ffi.C.mach_task_self_,20,info,count)==0)
    return tonumber(stats[0].size_in_use),tonumber(info[1]),math.floor(collectgarbage("count")*1024)
end
