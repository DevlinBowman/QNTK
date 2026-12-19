-- Vary service options once. Compare every partial existence question against
-- exhaustive direct submissions, including late refusal and a later fixed slot.
local S=require("lua.standard")
local T,a=S.Targets,S.Author
local open=require("lua.strata").open
local function warehouse(options)
    local defs=S.Definitions()
    local crates=defs:query("Crates","","list",a.list(a.ref(1),a.ref(2)))
    local bays=defs:query("Bays","item:ref","list",a.filter(a.list(a.ref(3),a.ref(4)),"bay",
        a.either(a.eq(a.arg("item"),a.ref(1)),a.eq(a.var("bay"),a.ref(3)))))
    local slots={{name="item",query=crates},{name="bay",query=bays},{name="rate",options=S.Options(options)}}
    local transfer=T.action("Transfer",slots)
    assert(not pcall(T.action,"Backwards",{slots[2],slots[1]}))
    assert(not pcall(T.action,"Ambiguous",{{name="item",query=crates,options=S.Options(options)}}))
    assert(not pcall(T.possible,transfer,"execution",{missing=0}))
    assert(not pcall(T.possible,transfer,"execution",{item=1}))
    local run=T.execute(transfer,{apply={
        a.set(a.arg("item"),"cost",a.arg("rate")),
        a.guard(a.eq(a.arg("bay"),a.ref(4)),"closed"),
        a.guard(a.eq(a.arg("rate"),3),"late"),
    }})
    local tests={}
    for _,item in ipairs({false,1,2}) do
        for _,bay in ipairs({false,3,4}) do
            for _,rate in ipairs({false,7,0,3}) do
                local fixed={item=item and a.ref(item) or nil,bay=bay and a.ref(bay) or nil,rate=rate or nil}
                local q=defs:query("Can"..#tests,"","bool",T.possible(transfer,"execution",fixed))
                tests[#tests+1]={query=q,item=item,bay=bay,rate=rate}
            end
        end
    end
    local admit=defs:query("Admit","","bool",T.possible(transfer,"admission",{bay=a.ref(3)}))
    local s=open(arg[1],S.Compose({entities={{id=1},{id=2},{id=3},{id=4}},fields={{"cost","int",0}}},
        defs:library(),run))
    local route=S.Route(transfer){source="item",target="bay",choice="rate"}
    local nextName,values=T.choices(s,1,transfer,{},{item=2})
    assert(nextName=="bay" and #values==1 and values[1]==3)
    local key,rates=T.choices(s,1,transfer,{},{item=1,bay=4})
    assert(key=="rate" and table.concat(rates,",")==table.concat(options,","))
    assert(s:query(1,transfer.admitted,{2,4,3})==0)
    return s,tests,route:candidates(s)({},1),admit
end

local function test(options)
    local s,tests,rows,admit=warehouse(options)
    local before=s:save()
    assert(#rows==3*#options and s:query(1,admit,{})==(#options==0 and 0 or 1))
    local success={}
    for i,row in ipairs(rows) do
        assert(row.args.rate==options[(i-1)%#options+1])
        if s:fork():submit(1,row.command,row.args) then success[#success+1]=row.args end
    end
    assert(#success==(options[#options]==3 and 1 or 0))
    for _,case in ipairs(tests) do
        local found=false
        for _,v in ipairs(success) do
            if (not case.item or case.item==v.item) and (not case.bay or case.bay==v.bay)
                and (not case.rate or case.rate==v.rate) then found=true end
        end
        assert((s:query(1,case.query,{})==1)==found,case.query.name)
    end
    assert(not s:submit(1,"Transfer",{2,4,3}))
    assert(not s:submit(1,"Transfer",{1,3,7}))
    assert(s:save()==before)
end
test({7,0,3})
test({7,3})
test({7,0})
test({})

-- A successful first service must skip an invalid later trial. A fixed
-- failing service must surface its error instead of disproving existence.
local function early()
    local Transfer=T.action("Transfer",{{name="service",options=S.Options{0,3}}})
    local run=T.execute(Transfer,{apply={
        a.when(a.eq(a.arg("service"),3),{a.discard(a.div(1,0))}),
    }})
    local s=open(arg[1],S.Compose({entities={{id=1}},definitions={
        S.Query("Any","","bool",T.possible(Transfer,"execution")),
        S.Query("Broken","","bool",T.possible(Transfer,"execution",{service=3})),
    }},run))
    local before=s:save()
    assert(s:query(1,"Any",{})==1)
    assert(not pcall(s.query,s,1,"Broken",{}) and s:save()==before)
end
early()

local function recursive()
    local test=S.Symbol("Query","Check",{params="",returns="bool"})
    local act=T.action("Loop",{})
    local run=T.execute(act,{apply={a.guard(test(),"cannot act")}})
    local ok,why=pcall(S.Compose,run,{definitions={S.Query(test,"","bool",T.possible(act,"execution"))}})
    assert(not ok and tostring(why):find("Loop.execute -> Check -> Loop.execute",1,true))
end
recursive()

-- A fourth input depends only on the third. Zero remains a real choice.
local function fourth()
    local defs=S.Definitions()
    local pool=defs:query("Pool","","list",a.list(a.ref(1)))
    local express=defs:query("Express","rate:int","bool",a.eq(a.arg("rate"),7))
    local act=T.action("Send",{
        {name="item",query=pool},{name="bay",query=pool},
        {name="rate",options=S.Options{7,3}},
        {name="service",options=S.Options{0,9},when=express,otherwise=2},
    })
    local run=T.execute(act,{apply={a.guard(a.eq(a.arg("service"),9),"last only")}})
    local last=defs:query("Last","","bool",T.possible(act,"execution",{service=9}))
    local blocked=defs:query("Blocked","","bool",T.possible(act,"execution",{rate=3,service=9}))
    local s=open(arg[1],S.Compose({entities={{id=1}}},run,defs:library()))
    local rows=S.Route(act){source="item",target="bay",choices={"rate","service"}}:candidates(s)({},1)
    assert(#rows==3 and rows[1].args.service==0 and rows[3].args.service==2)
    assert(s:query(1,last,{})==1 and s:query(1,blocked,{})==0)
    assert(s:query(1,act.admitted,{1,1,7,0})==1)
    assert(not s:submit(1,act,{1,1,3,9}) and s:submit(1,act,{1,1,7,9}))
end
fourth()
