-- Replay a seeded trace from clean setup and shrink a failing history by
-- deleting chunks. Only the same named invariant counts as a reproduction.
local T={}

function T.seeds(request,defaults)
    if not request then return defaults end
    local seed=assert(tonumber(request),"expected numeric seed")
    return {seed}
end

function T.random(seed)
    assert(seed>0 and seed<2147483647 and seed%1==0,"expected positive seed below 2147483647")
    return function(limit)
        seed=seed*48271%2147483647
        return seed%limit
    end
end

local function violation(message)
    return tostring(message):match("contract%[([^%]]+)%]")
end

local function omit(trace,start,size)
    local shorter={}
    for i,step in ipairs(trace) do
        if i<start or i>=start+size then shorter[#shorter+1]=step end
    end
    return shorter
end

local function reduce(trace,run,key)
    local size=math.max(1,math.floor(#trace/2))
    while size>0 do
        local start=1
        while start<=#trace do
            local shorter=omit(trace,start,size)
            local ok,why=pcall(run,shorter)
            if not ok and violation(why)==key then
                trace=shorter
                start=1
            else
                start=start+size
            end
        end
        size=math.floor(size/2)
    end
    return trace
end

function T.verify(seed,steps,run)
    local ok,result=pcall(run,steps)
    if ok then return result end
    local key=violation(result)
    if not key then error("seed="..seed.." "..tostring(result),0) end
    local minimal=reduce(steps,run,key)
    local lines={("seed=%d reduced=%d/%d"):format(seed,#minimal,#steps)}
    for i,step in ipairs(minimal) do lines[i+1]=table.concat(step," ") end
    local passed,why=pcall(run,minimal)
    assert(not passed and violation(why)==key,"non-reproducible failure for seed "..seed)
    error(table.concat(lines,"\n").."\n"..why,0)
end
return T
