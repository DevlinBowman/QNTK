-- Draw distinct identities from the session stream. Keep both the source and
-- the stream untouched when no random decision is needed.
local a=require("lua.author")
local C=require("lua.standard.collections")
local pool,chosen=a.var("select.pool"),a.var("select.chosen")
local count=a.var("select.count")

local function draw()
    local item=a.var("select.item")
    return {
        a.let("select.index",1),
        a.when(a.lt(1,a.count(pool)),{a.assign("select.index",a.sample(1,a.count(pool)))}),
        a.let("select.item",a.nth(pool,a.var("select.index"))),
        a.assign("select.chosen",a.append(chosen,item)),
        a.assign("select.pool",a.erase(pool,item)),
    }
end

return function(record,spec,candidates)
    assert(not spec.chooser and not spec.prompt and spec.forced==nil,"a sample has no chooser")
    local source=a.var("select.source")
    local steps={
        a.let("select.source",candidates),a.let("select.pool",source),
        a.let("select.count",spec.count or 1),
        a.require_available(a.between(count,0,a.count(source)),"invalid sample size"),
        a.require_available(C.allLive(source),"retired candidate"),
        a.let("select.chosen",a.empty()),
    }
    local take=a.times(count,draw())
    if record.order=="source" then
        local all=a.eq(count,a.count(source))
        steps[#steps+1]=a.when(all,{a.assign("select.chosen",source)})
        steps[#steps+1]=a.when(a.negate(all),{take})
    else
        steps[#steps+1]=take
    end
    if spec.count==nil then return steps,a.nth(chosen,1),"ref" end
    return steps,chosen,"list",source
end
