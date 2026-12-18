-- Derive edited declarations without mutating the originals. Track proposal
-- insertions so the catalog can verify their origin when fragments are composed.
local sequence=require("lua.sequence")
local M={}

function M.annotate(definition,key,value)
    local copy={}
    for k,v in pairs(definition) do copy[k]=v end
    copy[key]=value
    return copy
end

-- Entry checks and interventions both extend the admitted prefix. Keep
-- the next intervention immediately before the original application.
local _,checked,derive=require("lua.standard.symbols.expansions")("proposal insertion")
local function insert(definition,args)
    local steps,slot=args.steps,definition.admission or 1
    if args.intercept then
        slot=assert(definition.intervention,"missing proposal boundary for "..definition.name)
    end
    assert(definition.body[slot],"invalid insertion point for "..definition.name)
    local body={}
    for i,step in ipairs(sequence(definition.body,"program steps")) do
        if i==slot then
            for _,extra in ipairs(sequence(steps,"inserted steps")) do body[#body+1]=extra end
        end
        body[#body+1]=step
    end
    local copy=M.annotate(definition,"body",body)
    if definition.intervention then copy.intervention=definition.intervention+#steps end
    return copy
end

function M.admit(definition,steps)
    return derive(definition,insert,{steps=sequence(steps,"admission steps")})
end

function M.intercept(definition,step)
    assert(step,"missing intervention")
    return derive(definition,insert,{intercept=true,steps={step}})
end
M.checkInsertion=checked

return M
