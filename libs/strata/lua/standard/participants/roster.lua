-- Compile a stable participant order and a live right to act. Membership can
-- still determine ownership and simultaneous effect order during a suspension.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local sequence=require("lua.sequence")
local successor=require("lua.standard.participants.successor")
local Symbol=require("lua.symbol")
local P={}

local function handles(p,seats)
    local member=Symbol.define("Concept",p.member,{seats=seats})
    local function query(key,params,kind)
        return Symbol.define("Query",p[key],{params=params,returns=kind,
            anchor=params~="" and member or nil,result=kind~="bool" and member or nil})
    end
    local roster=Symbol.define("Query",p.members,{
        result=member,returns="list",params="",eligible=query("eligible","","list"),
        canAct=query("canAct","subject:ref","bool"),from=query("from","holder:ref","list"),
        next=query("next","holder:ref","ref"),
    })
    return {member=member,members=roster,eligible=roster.eligible,canAct=roster.canAct,
        from=roster.from,next=roster.next,records={Participants={[p.member]=p}}}
end

local function members(seats)
    -- An unconfigured declaration has no participants. Explicit rosters
    -- still require a valid nonempty seat list.
    if seats == nil then return a.empty(), false end
    local seen,order,member={},a.empty(),false
    for _,id in ipairs(sequence(seats,"participant seats")) do
        assert(type(id)=="number" and id>0 and id%1==0,"invalid participant seat")
        assert(not seen[id],"duplicate participant seat")
        seen[id]=true
        order=a.append(order,a.ref(id))
        local match=a.eq(a.arg("subject"),a.ref(id))
        member=member and a.either(member,match) or match
    end
    assert(#seats>0,"empty participant roster")
    return order,member
end

local function rotate(p)
    local before,after=a.var("before"),a.var("after")
    local seat,found=a.var("seat"),a.var("found")
    return {kind="query",name=p.from.name,declaration=p.from,params="holder:ref",result="list",body={
        a.let("before",a.empty()),a.let("after",a.empty()),a.let("found",false),
        a.each(a.invoke(p.members),"seat",{
            a.when(a.eq(a.arg("holder"),seat),{a.assign("found",true)}),
            a.when(found,{a.assign("after",a.append(after,seat))}),
            a.when(a.negate(found),{a.assign("before",a.append(before,seat))}),
        }),
        a.guard(found,"expected participant"),
        a.finish(a.union(after,before)),
    }}
end

function P.define(name,spec)
    local p={member=name,members=spec.list or name..".members",eligible=name..".eligible",
        canAct=name..".canAct",from=name..".from",next=name..".next"}
    local subject=a.arg("subject")
    local seats,member=members(spec.seats)
    local rule=name..".permission"
    local function eligible(order)
        if not spec.eligible then return order end
        return a.filter(order,"participant",a.invoke(rule,a.var("participant")))
    end
    local permitted=true
    if spec.eligible then permitted=spec.eligible(subject) end
    local library=handles(p,spec.seats)
    local nextSeat=successor(p.next,eligible(library.from(a.arg("holder"))))
    nextSeat.declaration=library.next
    library.definitions={
        D.query(library.members,"","list",seats),
        R.concept(library.member,{where=function() return member end}),
        D.query(rule,"subject:ref","bool",permitted),
        D.guarded_query(library.canAct,"subject:ref","bool",library.member(subject),a.invoke(rule,subject),false),
        D.query(library.eligible,"","list",eligible(library.members())),
        rotate(library),nextSeat,
    }
    return library
end

return require("lua.authoring.arguments").exports("S.Participants.",P)
