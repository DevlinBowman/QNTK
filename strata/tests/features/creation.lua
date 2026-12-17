-- Print vehicles and duplicate a damaged one under a different controller.
-- A copy takes its current charge and a historical rating but gets a fresh module.
local engine=require("lua.strata")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Creation=S.Creation
local subject,key=a.arg("subject"),a.arg("key")
local function install(c)
    return {a.let("module",a.create()),a.invoke("Module.attach",a.var("module"),c.instance)}
end

local printVehicle=Creation.define("Print",{
    params="key:int",template={field="blueprint",key=key},
    inherit={"rating","charge"},initial=function(c)
        return {{"model",c.model},{"driver",c.controller}}
    end,install=install,
})
local duplicate=Creation.define("Duplicate",{
    params="subject:ref",copy=subject,model=a.get(subject,"model"),
    requires={{"vehicle",a.lt(0,a.get(subject,"model"))}},
    inherit={"charge","model"},initial=function(c)
        local when=a.invoke("Creation.of",a.id(c.basis))
        return {{"rating",a.at(when,c.basis,"rating")},{"driver",c.controller}}
    end,install=install,
})
local function invalid(spec) assert(not pcall(Creation.define,"Invalid",spec)) end
invalid({})
invalid({copy=subject,template={key=key,field="blueprint"}})
invalid({copy=subject,inherit={"charge","charge"}})
invalid({copy=subject,inherit={"rating"},initial=function() return {{"rating",1}} end})

local function scrap(unit)
    local module=a.nth(a.invoke("Module.members",unit),1)
    return D.command("Scrap","subject:ref",{
        a.let("part",module),a.invoke("Module.detach",a.var("part")),a.retire(a.var("part")),
        a.invoke("Creation.retire",unit),
    })
end
local product=a.recover(a.arg("instance"))
local spec=S.compose({
    entities={{id=1},{id=2},{id=3},{id=4,blueprint=7,rating=10,charge=9},
        {id=5,blueprint=8},{id=6,blueprint=8}},
    fields={{"blueprint","int",0},{"rating","int",0},{"charge","int",0},
        {"model","int",0},{"driver","ref",1},{"used","bool",false}},
    definitions={
        D.command("Order","key:int",{},"ref",a.invoke("Print",key)),
        D.command("Fault","key:int",{a.discard(a.invoke("Print",key)),a.guard(false,"late refusal")}),
        D.command("Change","subject:ref",{
            a.set(subject,"rating",1),a.set(subject,"charge",2),a.set(subject,"used",true),
        }),
        D.command("Push","subject:ref",{},"event",a.enqueue(a.actor(),"Run",subject)),
        D.procedure("Run","subject:ref",{
            a.let("new",a.invoke("Duplicate",subject)),
            a.guard(a.eq(a.prompt("keep",a.controller(),0,1),1),"retry"),
        }),
        D.command("Next","",{a.resolve()}),scrap(subject),
    },
    rules={D.rule("after","Inspect","Creation.created",{
        a.guard(a.eq(a.count(a.invoke("Module.members",product)),1),"missing module"),
    })},
},Creation.library(),S.Attachment.define("Module",{unbound=3}),printVehicle,duplicate)

local s=engine.open(arg[1],spec)
local before=s:save()
local meta=s:record("Creation","Print")
for _,k in ipairs({0,6,8}) do
    assert(s:query(1,meta.allowed,{k})==0 and not s:submit(1,"Order",{k}))
end
assert(not s:submit(1,"Fault",{7}) and before==s:save())
local first=assert(s:submit(1,"Order",{7}))
assert(first==7 and s:submit(1,"Change",{first}))
local work=assert(s:submit(2,"Push",{first}))
assert(s:submit(1,"Next",{}) and not s:pending(1))
local receipt=s:query(1,"Creation.byWork",{work,1})
local copy=s:entry(s:position(receipt)).args[1]
local evidence=Creation.inspect(s,2,copy)
assert(evidence.kind=="copy" and evidence.basis==first and evidence.work==work)
assert(evidence.action~=0 and evidence.controller==2 and evidence.origin==2)
assert(s:get(copy,"charge")==2 and s:get(copy,"rating")==10 and s:get(copy,"used")==0)
assert(s:get(copy,"driver")==2 and s:get(first,"driver")==1)
local function part(unit) return s:query_items(1,"Module.members",{unit})[1] end
assert(part(first)~=part(copy))
s=s:restore(s:save())
before=s:save()
assert(not s:answer(2,s:pending(2),0) and before==s:save())
assert(s:answer(2,s:pending(2),1) and s:submit(1,"Scrap",{first}))
local prior=Creation.inspect(s,1,first)
assert(prior.retirement and prior.kind=="template" and prior.basis==4 and prior.model==7)
assert(s:query(1,"Creation.from",{first,1})==receipt and part(copy))
local fresh=assert(s:submit(1,"Order",{7}))
assert(fresh>copy and s:get(fresh,"charge")==9 and s:get(copy,"charge")==2)
assert(s:save()==s:replay():save())
