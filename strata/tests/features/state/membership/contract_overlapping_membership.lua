-- Exclusion applies within a group. An unrelated claim may precede the
-- conflict in index order and a shared owner must not mask a local duplicate.
local a=require("lua.author")
local C=require("tests.contracts.check")
local D=require("lua.standard.definition")
local one,two,unit=a.ref(1),a.ref(2),a.ref(3)
local function field(name,group)
    return {name,"list",0,membership={exclusive=group}}
end
local function put(owner,key) return a.set(owner,key,a.list(unit)) end
local empty=a.empty()
local s=require("lua.strata").open(arg[1],{
    entities={{id=1},{id=2},{id=3}},fields={
        {"active","bool",false,claim="status"},field("also","separate"),field("notes"),field("other"),field("seat","place"),
        field("reserve","place"),{"required","bool",false,requires="place"},
    },definitions={
        D.command("Start","",{put(one,"also"),put(one,"notes"),put(one,"other"),
            put(two,"other"),put(two,"seat"),a.set(unit,"required",true)}),
        D.command("Clash","",{put(one,"reserve")}),
        D.command("Duplicate","",{a.set(two,"other",a.list(unit,unit))}),
        D.command("Empty","",{a.set(two,"seat",empty)}),
        D.command("Keep","",{a.batch({a.set(two,"seat",a.get(two,"seat")),a.set(one,"notes",empty)})}),
        D.command("Retire","",{a.retire(two)}),
        D.command("Free","",{a.batch({a.set(unit,"required",false),a.set(two,"seat",empty)})}),
        D.command("Claim","",{a.set(two,"active",true)}),
        D.command("Release","",{a.set(two,"other",empty),a.retire(two)}),
        D.query("Shared","","list",a.owners("other",unit)),
        D.query("Location","","list",a.owners("seat",unit)),
    },
})
C.command(s,1,"Start",{})
local function owners()
    C.list("coexisting claims",s:query_items(1,"Shared",{}),{1,2})
    C.list("exclusive claim",s:query_items(1,"Location",{}),{2})
end
local function conflict(command,field,proposed,owner)
    local before=s:save()
    local row=s:probe(1,{{command=command,args={}}})[1].diagnostic
    C.equal(command.." code",row.code,"membership.conflict")
    C.equal(command.." subject",row.subject,3)
    C.equal(command.." owner",row.owner,2)
    C.equal(command.." field",row.current,field)
    C.equal(command.." proposed",row.proposed,proposed)
    C.equal(command.." new owner",row.proposed_owner,owner)
    C.unchanged("diagnostic isolation",s,before)
    C.fault(s,1,command,{},"duplicate membership")
    owners()
end
owners()
conflict("Clash","seat","reserve",1)
conflict("Duplicate","other","other",2)
C.fault(s,1,"Empty",{},"missing required membership")
C.fault(s,1,"Retire",{},"empty membership before retirement")
C.command(s,1,"Keep",{})
s=C.recover(s)
owners()
C.command(s,1,"Free",{})
local occupied=s:fork()
C.command(occupied,1,"Claim",{})
C.fault(occupied,1,"Release",{},"detach member before retirement")
C.recover(occupied)
C.command(s,1,"Release",{})
s=C.recover(s)
C.list("remaining owner",s:query_items(1,"Shared",{}),{1})
C.list("released claim",s:query_items(1,"Location",{}),{})
