-- Compose reusable definitions without mutating their source. Preserve
-- which transformations their authoring constructors actually performed.
local sequence=require("lua.sequence")
local owners=setmetatable({},{__mode="k"})
local linkers=setmetatable({},{__mode="k"})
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

-- A generated query can depend on definitions supplied by later fragments.
-- Specialize a fresh row per composition, including when a book is reused.
function M.linked(row,link)
    linkers[row]=link
    return row
end

function M.resolve(book)
    local byName
    for index,row in ipairs(book.definitions) do
        local link=linkers[row]
        if link then
            if not byName then
                byName={}
                for _,def in ipairs(book.definitions) do byName[def.name]=def end
            end
            book.definitions[index]=M.linked(link(byName,book.records),link)
        end
    end
end

function M.mark(owner,row)
    owners[row]=owner
    return row
end

function M.shared(row) return owners[row]~=nil end

function M.append(defs,seen,row)
    local owner=owners[row]
    if owner then
        if seen[row.name]==owner then return end
        seen[row.name]=owner
    end
    defs[#defs+1]=row
end

function M.record(target,collection,key,row)
    local previous=target[key]
    if previous and owners[row] and owners[previous]==owners[row] then return end
    assert(not previous,"duplicate record "..collection.."."..key)
    target[key]=row
end

return M
