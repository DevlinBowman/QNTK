-- A listener can withdraw a sibling, suspend and cause another publication.
-- The new binding may join that publication but never the one that created it.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local W=S.Bindings
local root=a.ref(1)
local function register(provider,n)
    return a.invoke("Bind",1,a.ref(provider),root,n,0,provider*10)
end
local generation=a.arg("generation")
local function respond(source,holder,strength)
    return {
        a.emit("Delivery",generation,source,holder,strength,a.anchor()),
        a.when(a.both(a.eq(generation,1),a.eq(a.event_count("Delivery"),1)),{
            a.when(a.get(root,"withdraw"),{W.release(a.ref(4))}),
            a.guard(a.eq(a.prompt("confirm",holder,0,1),1),"retry"),
            a.when(a.get(root,"repeatPulse"),{a.emit("Pulse",2)}),
        }),
    }
end
local book=S.compose({
    fields={{"withdraw","bool",false},{"repeatPulse","bool",false}},
    entities={{id=1},{id=2},{id=3},{id=4},{id=5}},definitions={
        D.fact("Pulse","generation:int"),
        D.fact("Delivery","generation:int sponsor:ref holder:ref strength:int cause:event"),
        D.command("Register","uses:int",{
            a.discard(register(3,a.arg("uses"))),a.discard(register(4,1)),
        }),
        D.command("Start","remove:bool nested:bool",{
            a.set(root,"withdraw",a.arg("remove")),a.set(root,"repeatPulse",a.arg("nested")),a.emit("Pulse",1),
        }),
        D.command("Later","",{a.emit("Pulse",3)}),
        D.query("Remaining","","list",W.match(1,root,"listener")),
    },rules={
        D.rule("after","Add","Pulse",{a.when(a.eq(generation,1),{a.discard(register(5,1))})}),
        W.listen("Observe","Pulse",1,root,respond),
    },
},W.library(1))
local base=require("lua.strata").open(arg[1],book)

local function model(uses,withdraw,nested)
    local remaining={[3]=uses==0 and math.huge or uses,[4]=1,[5]=1}
    local expected={}
    local function deliver(generation,id)
        if remaining[id]==0 then return end
        remaining[id]=remaining[id]-1
        expected[#expected+1]={generation,id}
    end
    deliver(1,3)
    if withdraw then remaining[4]=0 end
    if nested then for i=3,5 do deliver(2,i) end end
    deliver(1,4)
    for i=3,5 do deliver(3,i) end
    return expected,remaining[3]>0 and 1 or 0
end

local function verify(s,expected,count)
    local signals={}
    for _,event in ipairs(s:events("Pulse")) do signals[s:inputsAt(event).generation]=event end
    local deliveries=s:events("Delivery")
    C.equal("listener order",#deliveries,#expected)
    for i,delivery in ipairs(deliveries) do
        local row=s:inputsAt(delivery)
        local generation,id=unpack(expected[i])
        C.equal("listener order",row.generation,generation)
        C.equal("listener sponsor",row.sponsor,id)
        C.equal("listener holder",row.holder,id==5 and 1 or 2)
        C.equal("listener strength",row.strength,id*10)
        C.equal("pulse origin",row.cause,signals[generation])
    end
    C.equal("remaining bindings",#s:query_items(1,"Remaining",{}),count)
end

local function run(uses,withdraw,nested)
    local s=base:fork()
    assert(s:submit(2,"Register",{uses}))
    local args={withdraw,nested}
    local before=s:save()
    C.equal("await listener",s:probe(1,{{command="Start",args=args}})[1].status,"waiting")
    C.unchanged("reaction probe",s,before)
    assert(s:submit(1,"Start",args))
    C.equal("suspended deliveries",#s:events("Delivery"),1)
    C.equal("listener holder",s:pending(2)~=nil,true)
    C.equal("private response",s:pending(1),nil)
    s=C.recover(s)
    local pending=s:save()
    local ok,why=s:answer(2,s:pending(2),0)
    C.equal("retry",ok,nil)
    C.equal("refusal",why,"retry")
    C.unchanged("restore listener",s,pending)
    assert(s:answer(2,s:pending(2),1))
    assert(s:submit(1,"Later",{}))
    verify(C.recover(s),model(uses,withdraw==1,nested==1))
end
for uses=0,3 do
    for withdraw=0,1 do for nested=0,1 do run(uses,withdraw,nested) end end
end
