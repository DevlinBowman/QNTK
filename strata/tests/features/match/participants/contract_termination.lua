-- Competing checkpoints can disagree. The first decisive rule owns the
-- result, even when cleanup and completion listeners create more work.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local clock=S.Time.clock{name="Route",subject=a.ref(4),field="stage",initial="idle",stages={
    {name="idle"},{name="play",from={"idle"}},{name="done",from={"play"}},
}}
local function ticket(n)
    return a.emit("Ticket",n,a.enqueue(a.ref(2),"Notify",n))
end
local function invalid(checks,reason)
    local ok,why=pcall(S.Match.result,"Bad",{checks=checks})
    assert(not ok and why:find(reason,1,true),tostring(why))
end
invalid({{name=1}},"invalid result checkpoint")
invalid({{name=""}},"invalid result checkpoint")
invalid({{name="Check",qualifies=function() return true end}},"missing result policy")
local function setup(order)
    local roster=a.list(a.ref(order[1]),a.ref(order[2]),a.ref(order[3]))
    local verdict=S.Match.result("Verdict",{
        players=roster,event="Public",field="verdict",abort="EndContest",
        cleanup={a.each(roster,"seat",{a.set(a.var("seat"),"score",0)}),ticket(2)},
        checks={
            {name="High",on={name="AutoHigh",event="Examine",when=a.arg("enabled")},
                qualifies=function(id) return a.lt(1,a.get(id,"score")) end,
                decide=function(group) return a.lt(0,a.count(group)) end},
            {name="Last",qualifies=function(id) return a.lt(0,a.get(id,"score")) end,
                decide=function(group) return a.lt(a.count(group),2) end},
        },
    })
    local book={entities={{id=1},{id=2},{id=3},{id=4}},fields={{"score","int",0}},definitions={
        D.command("Set","x:int y:int z:int",{
            a.set(a.ref(1),"score",a.arg("x")),a.set(a.ref(2),"score",a.arg("y")),a.set(a.ref(3),"score",a.arg("z")),
        }),
        D.query("Active","","bool",verdict.active()),
        D.query("Default","","int",verdict.preview()),
        D.query("Other","","int",verdict.preview("Last")),
        D.query("Pending","","int",a.queued()),
        D.command("Normal","",{verdict.check(),verdict.check("Last")}),
        D.command("Reverse","",{verdict.check("Last"),verdict.check()}),
        D.command("Abort","",{verdict.check(),verdict.check("Last"),a.guard(false,"retry")}),
        D.procedure("Notify","serial:int",{}),
        D.fact("Examine","enabled:bool"),
        D.command("Auto","enabled:bool",{a.emit("Examine",a.arg("enabled"))}),
        D.fact("Ticket","serial:int work:event"),
    },rules={
        D.rule("after","Appeal","Verdict.decided",{ticket(3),verdict.check("Last")}),
        D.rule("after","Reconsider","Public",{ticket(4),verdict.check()}),
    }}
    local game=S.Match.install(book,"Contest",{clock=clock,terminal="done",result=verdict,
        open={clock.enter("play"),ticket(1)}})
    local s=require("lua.strata").open(arg[1],game)
    assert(s:submit(1,"Contest.start",{}))
    return s
end

local function predict(order,values,name)
    local qualified,seat={},nil
    for index,id in ipairs(order) do
        if values[id]>=(name=="High" and 2 or 1) then
            qualified[#qualified+1]=id
            seat=index
        end
    end
    if name=="High" and #qualified==0 or name=="Last" and #qualified>1 then return nil end
    local code=#qualified==1 and seat or 4
    return {name=name,qualified=qualified,code=code,winner=order[code]}
end

local function inspect(s,order,decision)
    local outcome=S.Match.inspectResult(s,"Contest")
    C.equal("result active",s:query(1,"Active",{}),decision and 0 or 1)
    local tickets=s:events("Ticket")
    C.equal("queue after judgement",s:query(1,"Pending",{}),decision and 0 or 1)
    C.equal("tickets",#tickets,decision and 4 or 1)
    for i,event in ipairs(tickets) do
        local row=s:inputsAt(event)
        C.equal("ticket order",row.serial,i)
        C.equal("terminal disposition",s:work_state(row.work).status,decision and "terminated" or "pending")
    end
    C.equal("decided once",#s:events("Verdict.decided"),decision and 1 or 0)
    C.equal("published once",#s:events("Public"),decision and 1 or 0)
    if not decision then return C.equal("no result",outcome.status,"ongoing") end
    C.equal("winning checkpoint",outcome.check,decision.name)
    C.equal("public outcome",C.only(s,"Public").outcome,decision.code)
    C.equal("outcome",outcome.code,decision.code)
    C.equal("winner",outcome.winner,decision.winner)
    C.equal("tie policy",outcome.status,decision.winner and "decided" or "adjudication")
    C.list("seats",outcome.players,order)
    C.list("qualifiers",outcome.qualified,decision.qualified)
    for _,id in ipairs(order) do C.equal("cleanup",s:get(id,"score"),0) end
    C.equal("match state",S.Match.inspect(s,1,"Contest").state,"complete")
    C.equal("terminal preview",s:query(1,"Default",{}),0)
    C.command(s,1,"Normal",{},"match complete")
end

local function check(base,order,values)
    local s=base:fork()
    assert(s:submit(1,"Set",values))
    local before=s:save()
    local high,last=predict(order,values,"High"),predict(order,values,"Last")
    C.equal("default preview",s:query(1,"Default",{}),high and high.code or 0,values)
    C.equal("other preview",s:query(1,"Other",{}),last and last.code or 0,values)
    C.unchanged("preview isolation",s,before)
    C.command(s,1,"Abort",{},"retry")
    local auto=s:fork()
    C.command(auto,1,"Auto",{false})
    C.equal("suppressed checkpoint",auto:get(4,"verdict"),0)
    C.command(auto,1,"Auto",{true})
    C.equal("listener outcome",auto:get(4,"verdict"),high and high.code or 0)
    inspect(C.recover(auto),order,high)
    for _,command in ipairs({"Normal","Reverse"}) do
        local branch=s:fork()
        C.command(branch,1,command,{})
        local decision=command=="Normal" and high or last or high
        inspect(C.recover(branch),order,decision)
        C.unchanged("checkpoint isolation",s,before)
    end
end

for first=1,3 do for second=1,3 do
    if first~=second then
        local order={first,second,6-first-second}
        local base=setup(order)
        for n=0,26 do check(base,order,{n%3,math.floor(n/3)%3,math.floor(n/9)}) end
    end
end end
