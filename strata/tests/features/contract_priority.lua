-- Explore every short declaration/pass history for two roster sizes and
-- two resolution orders. A plain list models pending work and pass consent.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local engine=require("lua.strata")

local function setup(size,order)
    local seats={}
    for i=1,size do seats[i]=a.ref(i) end
    local view=S.Prefabs.stack("Desk",{scope=a.ref(4),first=1,participants=a.list(unpack(seats)),
        resolution={order=order}})
    local book=S.compose({entities={{id=1},{id=2},{id=3},{id=4}},definitions={
        D.command("Offer","serial:int",{view.declare("Serve",a.arg("serial"))}),
        D.procedure("Serve","serial:int",{a.emit("Served",a.arg("serial"),a.controller())}),
        D.fact("Served","serial:int owner:ref"),
        D.query("At","index:int","event",view.pending(a.arg("index"))),
        D.query("Pass","","bool",view.canPass()),
        D.query("Offerable","","bool",view.canDeclare()),
    }},view)
    return engine.open(arg[1],book),view
end

local function nextState(state,serial,passing)
    local jobs={unpack(state.jobs)}
    local holder=state.holder%state.size+1
    local count=passing and state.count+1 or 0
    local served
    if not passing then
        local index=state.order=="newest" and 1 or #jobs+1
        table.insert(jobs,index,{serial=serial,owner=state.holder})
    elseif count==state.size then
        served=table.remove(jobs,1)
        holder=(jobs[1] or served).owner%state.size+1
        count=0
    end
    return {size=state.size,order=state.order,jobs=jobs,holder=holder,count=count},served
end

local function inspect(s,view,state)
    local pending=S.Pending.items(s,1,view)
    C.equal("pending count",#pending,#state.jobs)
    for index,job in ipairs(state.jobs) do
        C.equal("indexed position",s:query(1,"At",{index}),pending[index].work)
        C.equal("pending position",pending[index].inputs.serial,job.serial)
        C.equal("pending owner",pending[index].controller,job.owner)
    end
    C.equal("past last",s:query(1,"At",{#pending+1}),0)
    for actor=1,state.size do
        local entitled=actor==state.holder
        C.equal("holder",s:query(actor,"Offerable",{}),entitled and 1 or 0)
        C.equal("pass window",s:query(actor,"Pass",{}),entitled and #pending>0 and 1 or 0)
    end
end

local function play(s,view,state,serial,passing)
    local expected,served=nextState(state,serial,passing)
    local since=s:event()
    if passing then
        C.command(s,state.holder,view.pass,{})
        local receipt=C.only(s,view.records.Priority.Desk.receipt,since)
        C.equal("pass author",receipt.holder,state.holder)
        C.equal("pass count",receipt.count,state.count+1)
        C.equal("pass successor",receipt.next,state.holder%state.size+1)
    else
        C.command(s,state.holder,"Offer",{serial})
    end
    if served then
        local actual=C.only(s,"Served",since)
        C.equal("resolution order",actual.serial,served.serial)
        C.equal("resolution authority",actual.owner,served.owner)
    else
        C.equal("premature resolution",#s:events("Served",since),0)
    end
    return expected
end

local function explore(s,view,state,history)
    local ok,why=pcall(inspect,s,view,state)
    if not ok then error(history.."\n"..why,0) end
    if #history==7 then
        inspect(C.recover(s),view,state)
        return 1
    end
    local untouched=s:save()
    local other=state.holder%state.size+1
    C.command(s,other,"Offer",{9},"no priority")
    C.command(s,other,view.pass,{},"no priority")
    if #state.jobs==0 then C.command(s,state.holder,view.pass,{},"no priority") end
    local paths=0
    for _,passing in ipairs({false,true}) do
        if not passing or #state.jobs>0 then
            local branch=s:fork()
            local path=history..(passing and "P" or "D")
            local accepted,nextModel=pcall(play,branch,view,state,#path,passing)
            if not accepted then error(path.."\n"..nextModel,0) end
            if #path==4 then branch=C.recover(branch) end
            paths=paths+explore(branch,view,nextModel,path)
            C.unchanged("priority fork",s,untouched)
        end
    end
    return paths
end

local total=0
for _,order in ipairs({"newest","oldest"}) do
    for size=2,3 do
        local s,view=setup(size,order)
        local state={size=size,order=order,holder=1,count=0,jobs={}}
        local ok,paths=pcall(explore,s,view,state,"")
        if not ok then error(("order=%s seats=%d %s"):format(order,size,paths),0) end
        total=total+paths
    end
end
print(total,"priority histories")
