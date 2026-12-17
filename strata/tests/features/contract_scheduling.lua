-- Compare the indexed scheduler to independent FIFO lists of original
-- registration actions. Verify both delivery and cancellation receipts.
local game=require("tests.contracts.scheduling.game")
local C=require("tests.contracts.check")
local T=require("tests.contracts.trace")
local lib=arg[1]

local function inspect(s,queues)
    for actor,queue in ipairs(queues) do
        C.equal("next origin",s:query(actor,"Next",{}),queue[1] or 0)
        C.equal("outstanding uses",s:query(actor,"Count",{}),#queue)
        C.equal("active",s:query(actor,"Open",{}),#queue>0 and 1 or 0)
        C.equal("cancel admission",s:query(actor,"CanCancel",{}),#queue>0 and 1 or 0)
    end
end

local function receipt(s,signal,since,actor)
    local row,event=C.only(s,signal,since)
    C.equal("subject",row.subject,actor)
    return row,event
end

local function exercise(s,tickets,queues,step)
    local command,actor=unpack(step)
    local queue=queues[actor]
    local since=s:event()
    local reason=command=="Cancel" and #queue==0 and "Ticket.cancel.check.active"
        or command=="Refuse" and "refused" or nil
    C.command(s,actor,command,{},reason)
    if reason then return reason end
    if command=="Book" then
        local row,event=receipt(s,tickets.enqueued,since,actor)
        local origin=s:context(event).action
        C.equal("registration",row.origin,origin)
        queue[#queue+1]=origin
    elseif command=="Cancel" then
        local row=receipt(s,tickets.cancelled,since,actor)
        C.equal("cancel origin",row.origin,queue[1])
        queues[actor]={}
    elseif #queue==0 then
        C.equal("idle desk",#s:events(tickets.fired,since),0)
        return "idle"
    else
        local row=receipt(s,tickets.fired,since,actor)
        local _,boundary=C.only(s,"Bell",since)
        C.equal("firing boundary",row.boundary,boundary)
        C.equal("firing origin",row.origin,table.remove(queue,1))
        C.equal("final use",row.final,#queue==0 and 1 or 0)
    end
    return command
end

local function run(steps)
    local s,tickets=game(lib)
    local queues,counts={{},{},{}},{}
    for i,step in ipairs(steps) do
        local key=exercise(s,tickets,queues,step)
        counts[key]=(counts[key] or 0)+1
        if i%23==0 then s=C.recover(s) end
        inspect(s,queues)
    end
    inspect(C.recover(s),queues)
    return counts
end

local choices={"Book","Book","Cancel","Ring","Ring","Refuse"}
for _,seed in ipairs(T.seeds(arg[2],{41,211,1073})) do
    local steps,pick={},T.random(seed)
    for i=1,96 do steps[i]={choices[1+pick(#choices)],1+pick(3)} end
    local counts=T.verify(seed,steps,run)
    for _,key in ipairs({"Book","Cancel","Ring","idle","refused","Ticket.cancel.check.active"}) do
        assert(counts[key],"missing path "..key.." for seed "..seed)
    end
end
