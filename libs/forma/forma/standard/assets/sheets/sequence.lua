-- Translate sheet tags into ordinary Forma playback. Uniform clips keep
-- discrete scheduler steps while varied exposures share the same timeline.
local Regions=require("forma.standard.assets.sheets.regions")
local function order(f,options)
    if options.order then
        assert(not (options.first or options.last or options.direction),"order replaces the frame range")
        local result={}
        for i,n in ipairs(options.order) do
            assert(n%1==0 and n>=1 and n<=f.count,"invalid animation index")
            result[i]=n
        end
        assert(#result>0,"empty animation")
        return result
    end
    local first,last=options.first or 1,options.last or f.count
    assert(first>=1 and first%1==0 and last>=first and last%1==0 and last<=f.count,"bad clip range")
    local direction=options.direction or f.direction
    local reverse=direction=="reverse" or direction=="pingpong_reverse"
    assert(reverse or direction=="forward" or direction=="pingpong","unknown animation direction")
    local frames={}
    for i=first,last do frames[#frames+1]=reverse and last+first-i or i end
    if direction=="pingpong" or direction=="pingpong_reverse" then
        for i=#frames-1,2,-1 do frames[#frames+1]=frames[i] end
    end
    return frames
end

local function timing(f,frames,durations)
    local starts,total,uniform={},0,true
    if type(durations)=="table" then assert(#durations==#frames,"one exposure per step required") end
    local function exposure(i)
        if type(durations)=="table" then return durations[i] end
        return durations or Regions.duration(f,frames[i])
    end
    local step=exposure(1)
    for i in ipairs(frames) do
        starts[i]=total
        local duration=assert(exposure(i),"sheet has no playback interval")
        assert(duration>0 and duration<math.huge,"invalid frame duration")
        total=total+duration
        if duration~=step then uniform=false end
    end
    if uniform then return starts,#frames*step,step end
    return starts,total
end

return function(F,f,options)
    assert(F.clip,"animation playback needs the full Forma profile")
    local frames=order(f,options)
    local starts,total,step=timing(f,frames,options.durations)
    local field,marks=options.property or "frame",{}
    for key,index in pairs(options.marks or {}) do
        marks[key]=assert(starts[index],"invalid marker step")
    end
    local function sample(t)
        local lo,hi=1,#frames
        while lo<hi do
            local mid=math.ceil((lo+hi)/2)
            if starts[mid]/total<=t then lo=mid else hi=mid-1 end
        end
        return {[field]=frames[lo]}
    end
    if step then
        local cycle=F.frames {count=#frames,interval=step}
        sample=function(t) return {[field]=frames[cycle:preview(t).frame]} end
    end
    return F.clip {clock=options.clock,loop=options.loop,duration=total,step=step,marks=marks,sample=sample}
end
