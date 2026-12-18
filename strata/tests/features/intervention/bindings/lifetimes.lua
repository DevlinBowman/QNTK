-- Check dynamic control independently of source, conditional charges and nested event boundaries.
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard.watch")
local S=require("lua.strata")
local x,y=a.ref(1),a.ref(2)
local item=a.arg("item")
local function bind(uses,scope) return a.invoke("Bind",1,x,y,uses,scope,3) end
local defs={
    D.command("Grant","uses:int scope:int",{},"ref",bind(a.arg("uses"),a.arg("scope"))),
    D.command("Take","item:ref",{a.invoke("TransferBinding",item,a.actor())}),
    D.command("Give","item:ref",{a.invoke("TransferBinding",item,y)}),
    D.command("Remove","item:ref",{a.invoke("Revoke",item)}),
    D.fact("End","who:ref renew:bool"),
    D.command("Close","renew:bool",{a.emit("End",a.actor(),a.arg("renew"))}),
    D.command("Leave","",{W.release(a.actor())}),
    D.query("Active","","list",W.match(1,y,"candidate")),
}
local function reward(source,holder,strength)
    return {a.set(holder,"points",a.add(a.get(holder,"points"),strength)),
        a.set(source,"earned",a.add(a.get(source,"earned"),1))}
end
local rules={
    D.rule("after","Renew","End",{
        a.when(a.arg("renew"),{a.discard(bind(0,1)),a.emit("End",y,false)}),
    }),
    W.listen("Reward","End",1,y,reward,function(grant)
        return a.eq(a.get(grant,"holder"),a.arg("who"))
    end),
    W.expire_at("EndScope","End",1,function(grant)
        return a.eq(a.get(grant,"holder"),a.arg("who"))
    end),
}
local spec=D.compose({entities={{id=1},{id=2}},fields={{"points","int",0},{"earned","int",0}},
    definitions=defs,rules=rules},W.library(1))
local s=S.open(arg[1],spec)
assert(not s:submit(1,"Grant",{-1,0}) and not s:submit(1,"Grant",{0,-1}))
local grant=assert(s:submit(1,"Grant",{1,0}))
local before=s:save()
assert(not s:submit(2,"Take",{grant}) and not s:submit(1,"Remove",{2}) and s:save()==before)
assert(s:submit(1,"Give",{grant}))
assert(not s:submit(1,"Remove",{grant}))
assert(s:submit(1,"Close",{false}) and s:get(grant,"uses")==1)
s=s:restore(s:save())
assert(s:submit(2,"Close",{false}))
assert(s:get(1,"earned")==1 and s:get(2,"points")==3 and #s:query_items(1,"Active",{})==0)
local lasting=assert(s:submit(1,"Grant",{0,0}))
local expired=assert(s:submit(1,"Grant",{0,1}))
assert(s:submit(1,"Close",{true}))
assert(s:get(1,"points")==6 and #s:query_items(1,"Active",{})==2)
local receipts=s:events("Binding.expired")
assert(#receipts==1)
local fields=s:entry(s:position(receipts[1])).args
assert(#s:items(fields[2])==1 and s:items(fields[2])[1]==expired)
assert(s:entry(s:position(fields[1])).args[2]==1)
local branch=s:fork()
assert(branch:submit(2,"Leave",{}) and #branch:query_items(1,"Active",{})==0)
assert(s:submit(1,"Close",{false}))
assert(s:get(1,"points")==12 and #s:query_items(1,"Active",{})==1)
assert(s:submit(1,"Remove",{lasting}) and #s:query_items(1,"Active",{})==0)
assert(s:save()==s:replay():save())
