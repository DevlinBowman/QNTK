-- A listener can be controlled by a different player from the ordering
-- owner. Its withdrawal link must name the selected source, even after sorting.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local R=require("lua.standard.timing.reactions.dispatch")
local left,right=a.ref(1),a.ref(2)
local function source(member) return a.get(member,"source") end
local function controller() return right end
local function listener(order,explicit)
    return R.on{
        name="Activate",event="Signal",family="Jobs",order=order,subject=left,
        controller=controller,owners=a.list(left,right),owner=function() return left end,
        members=function() return a.list(a.ref(3),a.ref(4),a.ref(3),a.ref(5),a.ref(6)) end,
        source=explicit and source or nil,link=true,
        where=function(member) return a.negate(a.eq(member,a.ref(5))) end,
        key=function() return 1 end,
        eligible=function(member,origin,who)
            local valid=a.both(a.eq(who,right),a.negate(a.eq(member,a.ref(6))))
            return a.both(valid,a.eq(origin,explicit and source(member) or left))
        end,
        arguments=function(member,origin) return {member,origin} end,
    }
end
local function setup(order,explicit)
    return require("lua.strata").open(arg[1],{
        entities={{id=1},{id=2},{id=3},{id=4,source=2},{id=5},{id=6}},
        fields={{"source","ref",1}},routes={D.route("Jobs",1,"Serve")},
        definitions={
            D.fact("Signal",""),D.command("Start","",{a.emit("Signal")}),
            D.procedure("Serve","member:ref origin:ref",{}),
            D.command("Withdraw","",{a.withdraw(right)}),
            D.query("Jobs","","event_list",a.work_items("oldest")),
        },
        rules={listener(order,explicit)},
    })
end
local function check(order,explicit)
    local s=setup(order,explicit)
    assert(s:submit(1,"Start",{}))
    local ordered=order=="owner"
    if ordered then
        C.equal("hidden queue",#s:query_items(1,"Jobs",{}),0)
        C.equal("nonordering controller",s:pending(2),nil)
        s=C.recover(s)
        local q=s:pending(1)
        C.list("eligible listeners",q.choices,{3,4})
        assert(s:answer(1,q,4))
    end
    local work=s:query_items(1,"Jobs",{})
    C.equal("unique listeners",#work,2)
    for i,id in ipairs(work) do
        local expected=ordered and 5-i or 2+i
        C.equal("execution controller",s:work_control(id).controller,2)
        C.list("aligned listener",s:work(id).args,{expected,explicit and expected-2 or 1})
    end
    if explicit then C.command(s,1,"Withdraw",{})
    else
        local before=s:save()
        C.equal("missing link",s:probe(1,{{command="Withdraw"}})[1].status,"invalid")
        local ok,reason=s:submit(1,"Withdraw",{})
        C.equal("no withdrawal",ok,nil)
        C.equal("missing source",reason,"no linked work")
        C.unchanged("unchanged links",s,before)
    end
    s=C.recover(s)
    if explicit then
        C.list("withdraw by source",s:query_items(1,"Jobs",{}),{work[ordered and 2 or 1]})
    else C.list("unrelated withdrawal",s:query_items(1,"Jobs",{}),work) end
end
for _,order in ipairs({"stable","owner"}) do
    check(order,true)
    check(order,false)
end
