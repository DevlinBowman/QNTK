-- Attribute reductions to physical grants through the public prevention API.
-- A consumed grant may synchronously remove a later one in the same hit.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local lib=require("lua.standard")
local owner,other=a.ref(1),a.ref(2)
local function pool(name,expire)
    return lib.Prevention.define(name,{
        params="n:int",target=owner,kind=7,remaining="capacity",amount=a.arg("n"),chargeOnZero=expire,
        applies=function(grant) return a.eq(a.get(grant,"source"),owner) end,
    })
end
local grant=a.var("grant")
local function open()
    local book=D.compose({
        fields={{"capacity","int",0},{"withdraw","ref",1}},
        entities={{id=1},{id=2}},
        definitions={
            D.command("Grant","target:ref n:int uses:int",{
                a.let("grant",a.invoke("Bind",7,a.actor(),a.arg("target"),a.arg("uses"),0,0)),
                a.set(grant,"capacity",a.arg("n")),
            },"ref",grant),
            D.command("Shrink","n:int",{},"int",a.invoke("ShrinkPool",a.arg("n"))),
            D.command("Consume","n:int",{},"int",a.invoke("UsePool",a.arg("n"))),
            D.command("Link","second:ref",{a.set(owner,"withdraw",a.arg("second"))}),
        },
        rules={D.rule("after","Withdraw","ShrinkPool.used",{
            a.when(a.negate(a.eq(owner,a.get(owner,"withdraw"))),{
                a.invoke("Revoke",a.get(owner,"withdraw")),a.set(owner,"withdraw",owner),
            }),
        })},
    },lib.Bindings.library(1),pool("ShrinkPool",false),pool("UsePool",true))
    return S.open(arg[1],book)
end
local s=open()
local first=assert(s:submit(1,"Grant",{1,3,0}))
local second=assert(s:submit(1,"Grant",{1,7,1}))
local ignored=assert(s:submit(2,"Grant",{1,10,1}))
local distant=assert(s:submit(1,"Grant",{2,10,0}))
local meta=s:record("Prevention","ShrinkPool")
local before=s:save()
assert(s:query(1,meta.preview,{8})==0 and s:query(1,meta.preview,{13})==3)
assert(s:save()==before and not s:submit(1,"Shrink",{-1}) and s:save()==before)
local changed=s:fork()
assert(changed:submit(1,"Link",{second}))
assert(changed:submit(1,"Shrink",{8})==5 and #changed:events(meta.receipt)==1)
assert(changed:save()==changed:replay():save())
local charged=s:fork()
assert(charged:submit(1,"Consume",{3})==0)
local lines=charged:events("UsePool.used")
assert(#lines==2 and charged:entry(charged:position(lines[2])).args[5]==0)
assert(not pcall(charged.get,charged,second,"capacity"))
assert(s:submit(1,"Shrink",{3})==0 and s:get(second,"capacity")==7)
assert(not pcall(s.get,s,first,"capacity") and s:get(ignored,"uses")==1 and s:get(distant,"capacity")==10)
s=s:restore(s:save())
assert(s:submit(1,"Shrink",{10})==3 and s:save()==s:replay():save())
