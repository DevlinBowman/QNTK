-- Keep an independent model of ordered ownership, scores and identity
-- allocation while branch-local refusals, restores and retirement interleave.
local S=require("lua.strata")
local book=require("tests.support.history.transfer")
local C=require("tests.contracts.check")
local trace=require("tests.contracts.trace")
local retryStream=require("tests.support.history.retry_stream")
local function inspect(s,m)
    for seat=1,2 do
        C.list("ordered hand",s:at(nil,seat,"hand"),m[seat])
        C.equal("earned score",s:get(seat,"score"),m.score[seat])
        for _,card in ipairs(m[seat]) do C.list("only owner",s:find("hand",card),{seat}) end
    end
    C.equal("settled count",#s:events("Delivered"),m.turn)
    C.equal("confirmed once",#s:events("Accepted"),m.turn)
end

local function begin(s,m,from,to)
    local work=assert(s:submit(from,"Send",{from,to}))
    assert(s:submit(from,"Resolve",{}))
    local old=assert(s:pending(from))
    C.list("first offer",old.choices,m[from])
    assert(s:submit(to,"Pass",{}))
    C.equal("old chooser",s:pending(from),nil)
    local stale,reason=s:answer(from,old,m[from][1])
    C.equal("stale answer",stale,nil)
    C.equal("old question",reason,"stale revision")
    return work
end

local function pending(s,m,work,seat)
    local q=assert(s:pending(seat))
    C.list("transferred choices",q.choices,m[3-seat])
    local state=s:work_state(work)
    C.equal("still suspended",state.status,"suspended")
    C.equal("request linkage",state.request,s:event(q.id))
    return q
end

local function refuse(s,m,work,seat,card)
    local before=s:save()
    local value,reason=s:answer(seat,pending(s,m,work,seat),card)
    C.equal("rejected answer",value,nil)
    C.equal("late refusal",reason,"late refusal")
    C.unchanged("failed transfer",s,before)
    C.equal("no leaked confirmation",#s:query_items(seat,"Linked",{card}),0)
    pending(s,m,work,seat)
    inspect(s,m)
end

local function confirm(s,seat,card,expected)
    local linked=s:query_items(seat,"Linked",{card})
    C.equal("pending confirmation",#linked,1)
    local id=linked[1]
    C.equal("pending link",id,expected)
    assert(s:submit(seat,"Resolve",{}))
    local receipt=s:latest("Accepted")
    C.equal("accepted card",receipt.inputs.card,card)
    C.equal("accepted owner",receipt.inputs.owner,seat)
    C.equal("confirmation cause",s:work_of(receipt.event),id)
    C.equal("cleared link",#s:query_items(seat,"Linked",{card}),0)
end

local function finish(s,m,work,to,card)
    local q=pending(s,m,work,to)
    -- Supplying a fresh revision must not restore the former chooser's authority.
    local wrong,reason=s:answer(3-to,q,card)
    C.equal("former chooser",wrong,nil)
    C.equal("current question",reason,"unavailable request")
    assert(s:answer(to,q,card))
    C.equal("resolved once",s:work_state(work).status,"resolved")
    local delivery,n=s:latest("Delivered")
    C.equal("one receipt",n,m.turn+1)
    C.equal("card",delivery.inputs.card,card)
    C.equal("recipient",delivery.inputs.owner,to)
    C.equal("retired marker",delivery.inputs.marker,9+m.turn)
    C.equal("causal work",s:work_of(delivery.event),work)
    C.list("source at dispatch",s:at(work,3-to,"hand"),m[3-to])
    confirm(s,to,card,delivery.inputs.confirmation)
    return delivery
end

local function advance(m,from,to,index,roll)
    table.insert(m[to],table.remove(m[from],index))
    m.score[to]=m.score[to]+roll
    m.turn=m.turn+1
end

local function recover(s,turn,i)
    if i==2 and turn==84 then return retryStream(s) end
    if turn%6==0 and i~=1 then s=s:restore(s:save()) end
    if turn%8==0 and i==2 then s=s:replay() end
    return s
end

local function play(seed)
    local sessions={}
    for _,mode in ipairs({"inspection","replay","gameplay"}) do
        local s=S.open(arg[1],book(mode,seed))
        assert(s:submit(1,"Deal",{}))
        sessions[#sessions+1]=s
    end
    local m={{3,4,5},{6,7,8},score={0,0},turn=0}
    local pick=trace.random(seed)
    local roll=seed%256
    for turn=1,96 do
        local to=turn%2+1
        local from=3-to
        local index=pick(#m[from])+1
        local chosen=m[from][index]
        -- Reduce the seeded generator's multiplier and increment modulo 256.
        -- Each successful answer consumes exactly one word, refusals consume none.
        roll=(13*roll+95)%256
        for i,s in ipairs(sessions) do
            local work=begin(s,m,from,to)
            assert(s:submit(to,"Block",{true}))
            if i~=1 then refuse(s,m,work,to,chosen) end
            s=recover(s,turn,i)
            assert(s:submit(to,"Block",{false}))
            local receipt=finish(s,m,work,to,chosen)
            C.equal("random stream",receipt.inputs.roll,roll,{seed,turn,i})
            C.equal("period retirement",#s:events("Temporary"),i==1 and turn or 0)
            sessions[i]=s
        end
        advance(m,from,to,index,roll)
        for _,s in ipairs(sessions) do
            inspect(s,m)
            C.list("retained hand",s:latest("Delivered").inputs.hand,m[to])
        end
    end
    for i,s in ipairs(sessions) do
        inspect(i==3 and s:restore(s:save()) or C.recover(s),m)
    end
end
for _,seed in ipairs(trace.seeds(arg[2],{17,711})) do play(seed) end
