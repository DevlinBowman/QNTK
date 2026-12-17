-- Combine independently authored pulses on pending work using only public operations.
-- Each fragment branches on its own result even after copying, redirection and a wait.
local a=require("lua.author")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local work,unit=a.arg("work"),a.arg("unit")
local S=require("lua.standard")

local function pulse(name,amount)
    return D.ability(name,"unit:ref",{
        a.let("_result1",a.invoke("Pulse",unit,amount)),
        a.when(a.lt(0,a.var("_result1")),{a.invoke("Confirm",unit,a.var("_result1"))}),
    })
end

local first,second=pulse("First",1),pulse("Second",2)
local blocked=D.ability("Blocked","unit:ref",{a.require_available(false,"blocked")})
local program=S.Program.define("Pulses",{second,blocked})
local params="unit:ref parts:list"
local check=require("tests.contracts.check")
local function attach(spec) return program.attach(1,"Sequence","parts",first,spec) end
check.rejects("missing fragment input unit",attach,{base={unit},work="parts:list"})
check.rejects("incompatible fragment input unit",attach,{base={unit},work="unit:id parts:list"})
check.rejects("choose work or fragment arguments",attach,{base={unit},work=params,args={unit}})
local run=attach{base={unit},work=params,active=a.lt(a.get(unit,"charge"),a.get(unit,"limit"))}
local unrestricted=pulse("Unlimited",1)
local free=program.attach(3,"Free","parts",unrestricted,{base={unit},args={unit}})
local book={
    fields={{"shield","bool",false},{"charge","int",0},{"limit","int",8}},
    entities={{id=1},{id=2},{id=3,shield=true},{id=4},{id=5,[program.field]=1},{id=6,[program.field]=2}},
    definitions={
        D.query("Editable","key:int","bool",program.supports(a.arg("key"))),
        D.export(D.scope(D.procedure("Pulse","unit:ref amount:int",{
            a.let("passed",a.arg("amount")),
            a.when(a.get(unit,"shield"),{
                a.set(unit,"shield",false),a.assign("passed",0),
            }),
            a.set(unit,"charge",a.add(a.get(unit,"charge"),a.var("passed"))),
        },"int",a.var("passed")),"action")),
        D.fact("Accepted","unit:ref amount:int"),
        D.export(D.procedure("Confirm","unit:ref amount:int",{
            a.when(a.eq(a.prompt("accept",a.controller(),0,1),1),{
                a.emit("Accepted",unit,a.arg("amount")),
            }),
        })),
        first,second,blocked,unrestricted,
        D.scope(D.procedure("Sequence",params,S.Timing.resolve{
            apply=run.apply,completed=run.completed,invalid={},
        }),"chain"),
        D.procedure("Free","unit:ref parts:list",free.apply),
        D.command("Unrestricted","",{a.invoke("Free",a.ref(2),a.list(a.ref(4),a.ref(5)))}),
        D.command("Start","",{
            a.let("created",a.enqueue(a.actor(),"Sequence",a.ref(2),a.list(a.ref(4)))),
            program.bind(a.var("created"),"Sequence","parts"),
        },"event",a.var("created")),
        D.command("Append","work:event",{
            program.edit(1,work,a.ref(5),false),
        }),
        D.command("Unregistered","work:event",{program.edit(1,work,a.ref(2),false)}),
        D.command("Block","work:event",{program.edit(1,work,a.ref(6),true)}),
        D.command("Clone","work:event",{
            a.let("copy",a.copy_at(work)),
            a.retarget_at(a.var("copy"),"Sequence","unit",a.ref(3)),
            program.bind(a.var("copy"),"Sequence","parts"),
        },"event",a.var("copy")),
        D.command("Restrict","",{a.set(a.ref(2),"limit",1)}),
        D.command("Next","",{a.resolve()}),
        D.query("Chain","receipt:event","event",a.chain_of(a.arg("receipt"))),
        D.query("Parent","work:event","event",a.copied_from(work)),
    },
}

local function confirm(s,identity)
    local offer=assert(s:pending(1))
    assert(s:work_of(s:event(offer.id))==identity and offer.name=="accept")
    local before=s:save()
    assert(not s:answer(1,offer,2) and s:save()==before)
    s=s:restore(before)
    assert(s:answer(1,s:pending(1),1))
    return s
end

local s=engine.open(arg[1],D.compose(book,program))
assert(s:query(1,"Editable",{1})==1 and s:query(1,"Editable",{2})==0)
local unlimited=s:fork()
assert(unlimited:submit(1,"Restrict",{}))
assert(unlimited:submit(1,"Unrestricted",{}))
for i=1,2 do assert(unlimited:answer(1,unlimited:pending(1),1)) end
assert(unlimited:get(2,"charge")==3 and unlimited:replay():save()==unlimited:save())
local original=assert(s:submit(1,"Start",{}))
local clean=s:save()
assert(not s:submit(1,"Unregistered",{original}) and s:save()==clean)
assert(s:submit(1,"Append",{original}))
local changes=S.Program.changes(s,1,"Pulses",original)
assert(#changes==1 and not changes[1].replace and changes[1].before[1]==4 and changes[1].after[2]==5)
local branch=s:fork()
for _=1,2 do assert(branch:submit(1,"Block",{original})) end
assert(#S.Program.changes(branch,1,"Pulses",original)==2)
assert(branch:submit(1,"Append",{original}))
assert(branch:submit(1,"Next",{}) and branch:work_state(original).status=="failed")
assert(not branch:pending(1) and branch:get(2,"charge")==0)
local limited=s:fork()
assert(limited:submit(1,"Restrict",{}))
assert(limited:submit(1,"Next",{}))
limited=confirm(limited,original)
assert(not limited:pending(1) and limited:get(2,"charge")==1)
assert(limited:replay():save()==limited:save())
local copy=assert(s:submit(1,"Clone",{original}))
assert(#s:query_items(1,"Pulses.initial",{original})==1 and #s:query_items(1,"Pulses.initial",{copy})==2)
assert(#s:query_items(1,"Pulses.current",{original})==2 and #S.Program.changes(s,1,"Pulses",copy)==0)
assert(copy~=original and s:query(1,"Parent",{copy})==original)
assert(s:submit(1,"Next",{}) and s:get(3,"charge")==2)
s=confirm(s,copy)
assert(not s:pending(1) and s:work(original).args[1]==2 and s:get(2,"charge")==0)
assert(s:submit(1,"Next",{}) and s:get(2,"charge")==1)
s=confirm(s,original)
assert(s:get(2,"charge")==3)
s=confirm(s,original)
assert(not s:pending(1) and #s:events("Accepted")==3)
-- The nearest chain names the individual Ability fragment. Its parent is
-- the trusted adapter within the enclosing Sequence for that work identity.
local chains={}
local fragments={"Second","First","Second"}
for i,event in ipairs(s:events("Accepted")) do
    local args=s:entry(s:position(event)).args
    local expected=i==1 and copy or original
    assert(s:work_of(event)==expected and args[1]==(i==1 and 3 or 2) and args[2]==(i==2 and 1 or 2))
    local fragment=s:query(1,"Chain",{event})
    local call=s:entry(s:position(fragment))
    assert(call.name==fragments[i])
    local adapter=s:entry(call.parent)
    assert(adapter.name==fragments[i]..".run")
    chains[i]=s:event(adapter.parent)
    assert(s:entry(adapter.parent).name=="Sequence" and s:work_of(chains[i])==expected)
end
assert(chains[1]~=chains[2] and chains[2]==chains[3])
local before=s:save()
assert(not s:submit(1,"Append",{original}) and s:save()==before)
assert(before==s:replay():save())
