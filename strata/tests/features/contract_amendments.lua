-- Unlimited and finite replacements compete on the same proposal. A change
-- of order can remove eligibility, but a failed proposal never spends a use.
local S=require("lua.standard")
local T=S.Timing
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local ship=S.Symbols.define("Action","Ship")
local park=S.Symbols.define("Action","Park")
local amount=a.arg("amount")
local policy={actions={ship,park},chooser=a.ref(2),bindings=a.list(a.ref(3),a.ref(4)),
    key=function(item) return a.get(item,"offer") end,when=a.lt(0,amount),
    profile={activation=T.Proposal,execution=T.Transform,ordering=T.AffectedController,repetition=T.OncePerProposal}}
local function catalog() return T.replacements("Toll",policy) end
local function invalid(key,term,fragment)
    local book=catalog()
    local ok,why=pcall(book.add,book,ship,key,term)
    C.equal("invalid amendment",ok,false)
    assert(why:find(fragment,1,true),why)
    book:add(ship,1,{value=0})
end
for _,n in ipairs({0,-1,0.25,2147483648,"1"}) do
    invalid(n,{value=1},"invalid replacement key")
    invalid(1,{value=1,uses=n},"invalid replacement uses")
end
invalid(1,{value=0,declaration="other"},"invalid replacement declaration")
local unlimited=catalog()
C.rejects("unsupported replacement proposal",unlimited.add,unlimited,"Missing",1,{value=0})
unlimited:add(ship,1,{value=0})
local unrestricted=unlimited:compile()
C.equal("no use counter",unrestricted.fields,nil)
local malformed={}
for key,value in pairs(policy) do malformed[key]=value end
malformed.actions={S.Symbols.define("Query","Wrong")}
C.rejects("invalid replacement action",T.replacements,"Invalid",malformed)
local rules=catalog()
local free=rules:add("Ship",1,{value=0})
local double=rules:add(ship,2,{value=a.add(amount,amount),uses=1})
local fragment,methods=rules:compile()
C.equal("unmodified proposal",methods.Park,nil)
local charge=a.invoke(methods.Ship,a.ref(1),amount)
local base=require("lua.strata").open(arg[1],S.compose({
    entities={{id=1},{id=2},{id=3,offer=1},{id=4,offer=2}},
    fields={{"offer","int",0},{"paid","int",-1}},
    definitions={D.command("Bill","amount:int fail:bool",{
        a.set(a.ref(1),"paid",charge),a.guard(a.negate(a.arg("fail")),"rejected"),
    })},
},fragment))
local function decision(fail)
    local s=base:fork()
    C.command(s,1,"Bill",{0,false})
    C.equal("inactive proposal",#s:events(free.receipt),0)
    assert(s:submit(1,"Bill",{7,fail or false}))
    C.list("eligible members",s:pending(2).choices,{3,4})
    return C.recover(s)
end
local rejected=decision(true)
local before=rejected:save()
local ok,reason=rejected:answer(2,rejected:pending(2),4)
C.equal("late refusal",ok,nil)
C.equal("proposal failure",reason,"rejected")
C.unchanged("failed amendment",rejected,before)
C.equal("failed use restored",T.remaining(rejected,4,double),1)
C.recover(rejected)
for _,id in ipairs({3,4}) do
    local s=decision()
    assert(s:answer(2,s:pending(2),id))
    C.equal("zeroed total",s:get(1,"paid"),0)
    C.equal("unlimited",T.remaining(s,3,free),nil)
    C.equal("limited",T.remaining(s,4,double),id==3 and 1 or 0)
    local facts=s:events(free.receipt)
    C.equal("reconsidered eligibility",#facts,id==3 and 1 or 2)
    local last=s:inputsAt(facts[#facts],free.receipt)
    C.equal("last member",last.member,3)
    C.equal("updated proposal",last.before,id==3 and 7 or 14)
    if id==4 then
        C.command(s,1,"Bill",{9,true},"rejected")
        C.command(s,1,"Bill",{9,false})
        C.equal("singleton applies once",#s:events(free.receipt),3)
    end
    C.recover(s)
end
