-- Exercise a once-per-round response to a mixed debit under independent credit
-- and trigger ordering. Only the winning obligation can copy its earning work.
local open=require("tests.support.commitment.scenario")
local P=require("lua.standard").Payment
local function args(s,event) return s:entry(s:position(event)).args end
local function inspect(s,id) return P.inspectObligation(s,1,"Cost",id) end
local function balance(s,id,total,reserved)
    assert(s:query(1,"Units.balance",{id})==total)
    assert(s:query(1,"Units.available",{id})==total-reserved)
end

local function pending(order,preference)
    local s=open(arg[1],order,preference)
    local before=s:save()
    assert(s:probe(2,{{command="Pay",args={7,6}}})[1].status=="waiting" and s:save()==before)
    assert(s:submit(2,"Pay",{7,6}))
    assert(s:pending(1).name=="support" and not s:pending(2))
    local reserved=args(s,s:events("Support.reserved")[1])
    local token,first,line=reserved[2],reserved[3],reserved[4]
    local spent=args(s,line)
    assert(spent[1]==inspect(s,first).debit and spent[5]==first)
    balance(s,2,3,1)
    return s:restore(s:save()),token,first,spent[4]
end

local function interrupts()
    local s,token,first=pending("oldest","first")
    local declined=s:fork()
    assert(declined:answer(1,declined:pending(1),0)==first and not declined:pending(1))
    assert(#declined:events("Support.cancelled")==1 and declined:query(1,"Support.available",{1})==1)
    assert(declined:submit(2,"Pay",{2,1}) and declined:pending(1))
    local stolen=s:fork()
    assert(stolen:submit(2,"Steal",{}) and stolen:answer(1,stolen:pending(1),1)==first)
    assert(stolen:query(1,"Support.available",{1})==1 and inspect(stolen,first).obligor==2)
    assert(stolen:submit(1,"Finish",{first})==0 and not stolen:pending(1))
    balance(stolen,2,9,0)
    assert(s:submit(2,"Turn",{}))
    local before=s:save()
    assert(not s:submit(2,"Consume",{token}) and s:save()==before)
    assert(s:answer(1,s:pending(1),1)==first and inspect(s,first).obligor==2)
    assert(#s:events("Support.consumed")==0 and s:save()==s:replay():save())
end

local function compete(s,first)
    local second=assert(s:submit(2,"Compete",{2,1}))
    assert(s:pending(1).name=="support" and #s:events("Support.reserved")==1)
    balance(s,2,2,2)
    local before=s:save()
    assert(not s:submit(2,"Compete",{1,0}) and s:save()==before)
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),1)==first)
    assert(#s:events("Support.consumed")==1 and inspect(s,first).obligor==3)
    assert(inspect(s,second).obligor==2 and s:query(1,"Support.available",{1})==0)
    balance(s,3,7,1)
    balance(s,2,2,1)
    assert(s:submit(2,"Finish",{second})==0 and not s:pending(1))
    assert(#s:events("Copied")==0 and inspect(s,second).status=="released")
    balance(s,2,3,0)
    assert(s:submit(1,"Edit",{first,3}) and s:submit(2,"Other",{}))
    balance(s,2,2,0)
    balance(s,3,7,3)
    return s
end

local function settle(s,first)
    assert(s:submit(2,"Finish",{first})==1 and s:submit(1,"Leave",{}))
    local bill=inspect(s,first)
    assert(bill.status=="settled" and bill.charged==9 and bill.finalDebit~=0)
    balance(s,3,4,0)
    balance(s,2,2,0)
    assert(#s:events("Copied")==0 and s:save()==s:replay():save())
end

local function copies(s,first,earned,n)
    assert(s:submit(1,"Leave",{}) and s:submit(2,"Finish",{first}))
    assert(inspect(s,first).status=="released")
    balance(s,2,8,0)
    balance(s,3,7,0)
    assert(s:pending(1).name=="newTarget" and not s:pending(2))
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),1))
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),1)==0)
    local events=s:events("Copied")
    local left,right=args(s,events[1])[3],args(s,events[2])[3]
    assert(#events==2 and left~=right and s:work(left).depth==2 and s:work(right).depth==1)
    for _,work in ipairs({left,right}) do
        assert(s:query(1,"CopyOf",{work})==earned)
        assert(s:work(work).args[2]==n and s:work(work).controller==1)
    end
    local before=s:save()
    assert(not s:submit(1,"Reverse",{inspect(s,first).debit}) and not s:submit(1,"Finish",{first}))
    assert(s:save()==before and s:submit(1,"Idle",{}))
    local idle=s:revision()
    assert(s:submit(1,"Retarget",{left}) and s:work(right).args[1]==1 and s:work(left).args[1]==2)
    assert(s:submit(1,"Deliver",{}) and s:submit(1,"Deliver",{}))
    local omitted=s:replay(idle)
    assert(omitted:get(1,"idle")==0 and s:get(1,"idle")==1)
    for _,result in ipairs({s,omitted}) do
        balance(result,1,n,0)
        balance(result,2,8+n,0)
        assert(result:save()==result:replay():save())
    end
end

interrupts()
for _,order in ipairs({"oldest","newest"}) do
    local implicit,_,_,selected=pending(order)
    local explicit,_,_,expected=pending(order,"first")
    assert(selected==expected and implicit:save()==explicit:save())
    for _,preference in ipairs({"first","last"}) do
        local s,_,first,gift=pending(order,preference)
        local n=((order=="oldest")==(preference=="first")) and 3 or 4
        assert(args(s,gift)[3]==n)
        s=compete(s,first)
        settle(s:fork(),first)
        copies(s,first,s:work_of(gift),n)
    end
end
