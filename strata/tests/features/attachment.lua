-- Move a borrowed module between vehicles in different inventories. Its
-- controller follows the vehicle while its owner and earlier binding survive.
local S=require("lua.standard")
local engine=require("lua.strata")
local D=require("lua.standard.definition")
local C=require("lua.standard.collections")
local a=require("lua.author")
local member,host=a.arg("member"),a.arg("host")
local function owner(item) return a.get(item,"owner") end
local function rack(vehicle) return owner(vehicle) end
local link=S.Attachment.define("Module",{
    unbound=7,follow={{field="pilot",release=owner}},
    order=function(unit,read) return read(read(unit,"owner"),"rack") end,
    requires={{"vehicle",a.get(host,"vehicle")},{"module",a.get(member,"module")}},
    attach={writes=function(c) return {C.add(rack(c.host),"rack",c.member)} end},
    detach={writes=function(c) return {C.remove(rack(c.previous),"rack",c.member)} end},
    move={
        requires={{"pilot",a.eq(a.actor(),a.get(member,"pilot")),reason="wrong pilot"}},
        writes=function(c)
            local from,to=rack(c.previous),rack(c.host)
            return {a.when(a.negate(a.eq(from,to)),{
                C.remove(from,"rack",c.member),C.add(to,"rack",c.member),
            })}
        end,
    },
})
local function change(name,verb)
    return D.command(name,"member:ref host:ref",{a.invoke("Module."..verb,member,host)})
end
local spec=S.compose({
    fields={{"owner","ref",1},{"pilot","ref",1},{"vehicle","bool",false},{"module","bool",false},
        S.Zone.field("rack",{exclusive="inventory"})},
    entities={{id=1},{id=2},{id=3,vehicle=true},{id=4,vehicle=true,owner=2,pilot=2},
        {id=5,module=true},{id=6,module=true},{id=7}},
    definitions={
        change("Mount","attach"),change("Move","move"),
        D.command("Release","host:ref",{a.invoke("Module.release",a.invoke("Module.members",host))}),
        D.command("Uninstall","member:ref",{a.invoke("Module.detach",member)}),
        D.command("Abort","member:ref host:ref",{a.invoke("Module.move",member,host),a.guard(false,"abort")}),
        D.command("Reassign","host:ref pilot:ref",{
            a.set(host,"pilot",a.arg("pilot")),a.invoke("Module.refresh",host),
        }),
        D.fact("Observed","member:ref controller:ref"),
    },
    rules={D.rule("after","RedirectLater","Module.detached",{
        a.when(a.both(a.eq(member,a.ref(6)),a.eq(host,a.ref(3))),{
            a.invoke("Module.move",a.ref(5),a.ref(4)),
        }),
    }),D.rule("after","ReadTransfer","Module.moved",{
        a.guard(a.has_member("rack",owner(host),member),"incomplete inventory"),
        a.emit("Observed",member,a.get(member,"pilot")),
    })},
},link)
local s=engine.open(arg[1],spec)
local meta=s:record("Attachment","Module")
local function members(name,...) return table.concat(s:query_items(1,"Module."..name,{...}),",") end
assert(s:submit(1,"Mount",{6,3}) and s:submit(1,"Mount",{5,3}))
assert(members("members",3)=="6,5" and members("indexed",7)=="")
local branch=s:fork()
assert(branch:submit(1,"Release",{3}))
assert(#branch:events(meta.detach.event)==1 and branch:query(1,"Module.host",{5})==4)
assert(branch:query(1,meta.binding,{5})==branch:events(meta.move.event)[1])
assert(branch:query(1,meta.binding,{6})==0 and branch:save()==branch:replay():save())
local before=s:save()
assert(s:query(1,meta.move.allowed,{6,4})==1 and s:query(2,meta.move.allowed,{6,4})==0)
assert(not s:submit(2,"Move",{6,4}) and not s:submit(1,"Move",{6,3}))
assert(not s:submit(1,"Mount",{6,4}) and not s:submit(1,"Abort",{6,4}) and s:save()==before)
assert(s:submit(1,"Move",{6,4}) and s:get(6,"pilot")==2 and s:get(6,"owner")==1)
local changeEvent=s:events(meta.move.event)[1]
local row=s:entry(s:position(changeEvent))
assert(row.args[1]==6 and row.args[2]==4 and row.args[3]==3)
assert(s:entry(s:position(s:events("Observed")[1])).args[2]==2)
assert(members("members",3)=="5" and members("members",4)=="6")
s=s:restore(s:save())
local former=s:event(row.parent)
assert(members("membersAt",3,former)=="6,5")
assert(s:query(1,"Module.hostAt",{6,former})==3 and s:query(1,"Module.hostAt",{6,changeEvent})==4)
assert(s:query(1,"Module.isAttachedAt",{6,former})==1 and s:query(1,"Module.isAttachedAt",{6,0})==0)
assert(s:submit(2,"Reassign",{4,1}) and s:get(6,"pilot")==1)
assert(s:submit(1,"Reassign",{4,2}) and s:get(6,"pilot")==2)
assert(s:submit(2,"Uninstall",{6}) and s:get(6,"pilot")==1)
assert(s:query(1,"Module.isAttached",{6})==0 and members("members",4)=="")
assert(not s:submit(2,"Uninstall",{6}) and s:save()==s:replay():save())
