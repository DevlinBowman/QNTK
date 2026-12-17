-- A buried protection can preempt two rewards, create a new response and invalidate
-- a pending effect. Choosing, resolving and cancelling retain the original work identities.
local S=require("lua.strata")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local a=require("lua.author")
local me=a.actor()
local function record(value)
    return a.set(me,"order",a.add(a.mul(10,a.get(me,"order")),value))
end
local base={
    entities={{id=1}},fields={{"order","int",0},{"protected","bool",false}},
    definitions={
        D.procedure("Reward","n:int",{record(a.arg("n"))}),
        D.procedure("Penalty","",{record(9)}),
        D.procedure("Protect","",{a.set(me,"protected",true),a.queue(me,"Response")}),
        D.procedure("Response","",{record(3)}),
        D.procedure("Other","",{}),
        D.command("Start","",{a.queue(me,"Reward",1),a.queue(me,"Protect"),
            a.queue(me,"Penalty"),a.queue(me,"Reward",2)}),
        D.command("Add","",{a.queue(me,"Other")}),
        D.command("Next","",{a.invoke("Settle")}),
        D.query("At","depth:int","event",a.work_at(a.arg("depth"))),
    },
}

local function book(tie)
    return D.compose(base,R.resolution("Settle",{
        started="Settling",tiers={{"Protect","Response"},{"Penalty"},{"Reward"}},tie=tie,
        cancelWhen=function(work)
            return a.both(a.matching_at(work,"Penalty"),a.get(me,"protected"))
        end,
    }))
end

local function run(tie,result)
    local s=S.open(arg[1],book(tie))
    local function nextItem() return s:query(1,"Settle.next",{}) end
    assert(nextItem()==0 and not s:submit(1,"Next",{}))
    assert(s:submit(1,"Start",{}))
    local saved=s:save()
    local penalty=s:query(1,"At",{2})
    assert(nextItem()==s:query(1,"At",{3}) and saved==s:save())
    assert(s:submit(1,"Next",{}) and s:work(nextItem()).name=="Response")
    s=s:restore(s:save())
    assert(s:submit(1,"Next",{}) and nextItem()==penalty)
    assert(s:submit(1,"Next",{}) and s:get(1,"order")==3)
    local cancellation=s:entry(s:size()-2)
    assert(cancellation.kind=="cancel" and cancellation.reference==s:position(penalty))
    assert(s:submit(1,"Next",{}) and s:submit(1,"Next",{}))
    assert(s:get(1,"order")==result and nextItem()==0 and s:replay():save()==s:save())
    local started=s:events("Settling")
    assert(#started==4)
    for _,event in ipairs(started) do
        local args=s:entry(s:position(event)).args
        assert(args[1]~=penalty and args[2]==1)
    end
    assert(s:submit(1,"Add",{}))
    local before=s:save()
    local ok,reason=s:submit(1,"Next",{})
    assert(not ok and reason=="Settle.unranked" and before==s:save())
end
run("oldest",312)
run("newest",321)
assert(not pcall(R.resolution,"Bad",{tiers={{"Protect"},{"Protect"}},tie="oldest"}))
assert(not pcall(R.resolution,"Bad",{tiers={{"Protect"}}}))
local ok,issues=S.check(arg[1],D.compose(base,R.resolution("Settle",{tiers={{"Missing"}},tie="oldest"})))
assert(not ok and issues[1].constraint=="Missing")
