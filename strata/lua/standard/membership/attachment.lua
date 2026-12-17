-- Bind a dependent to one host using its own reference field. Host changes,
-- inherited fields and game-owned placement writes take effect in one batch.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local sequence=require("lua.sequence")
local inheritance=require("lua.standard.membership.attachment.inheritance")
local container=require("lua.standard.membership.attachment.container")
local lifetime=require("lua.standard.membership.attachment.lifetime")
local M={}

local function extend(out,steps)
    for _,step in ipairs(sequence(steps or {},"attachment steps")) do out[#out+1]=step end
end

-- Some games define the order through another collection, such as the inventory
-- of the host's owner. Use the same ordering rule when reading a prior event.
local function ordered(link,host,at)
    local item=a.var("dependent")
    local function read(unit,key)
        if at then return a.at(at,unit,key) end
        return a.get(unit,key)
    end
    local pool=link.order(host,read)
    return a.filter(pool,"dependent",a.eq(read(item,link.field),host))
end

local function queries(link)
    local name,empty=link.name,link.empty
    local member,host=a.arg("member"),a.arg("host")
    local assigned=a.get(member,link.field)
    local previous=a.at(a.arg("at"),member,link.field)
    local valid=a.negate(a.eq(host,empty))
    local items=a.invoke(name..".indexed",host)
    if link.order then items=ordered(link,host) end
    local defs={
        D.query(name..".isAttached","member:ref","bool",a.negate(a.eq(assigned,empty))),
        D.guarded_query(name..".origin","member:ref","ref",a.eq(assigned,empty),member,assigned),
        D.guarded_query(name..".originAt","member:ref at:event","ref",a.eq(previous,empty),member,previous),
        D.query(name..".host","member:ref","ref",assigned),
        D.query(name..".hostAt","member:ref at:event","ref",previous),
        D.query(name..".isAttachedAt","member:ref at:event","bool",a.negate(a.eq(previous,empty))),
        D.guarded_query(name..".indexed","host:ref","list",valid,a.lookup(link.field,host),a.empty()),
        D.guarded_query(name..".members","host:ref","list",valid,items,a.empty()),
    }
    if link.order then
        local prior=ordered(link,host,a.arg("at"))
        defs[#defs+1]=D.guarded_query(name..".membersAt","host:ref at:event","list",valid,prior,a.empty())
    end
    if #link.follow>0 then
        local changes=inheritance.writes(link,a.var("dependent"),host)
        defs[#defs+1]=D.procedure(name..".refresh","host:ref",{
            a.each(a.invoke(name..".indexed",host),"dependent",{a.batch(changes)}),
        })
    end
    return {definitions=defs}
end

local function requirements(link,kind,op,c)
    local bound=a.invoke(link.name..".isAttached",c.member)
    local checks={{"attachment",kind=="attach" and a.negate(bound) or bound,parameter=link.key,
        reason=kind=="attach" and "already attached" or "unattached member"}}
    if c.host then
        local reserved=a.either(a.eq(c.host,link.empty),a.eq(c.member,link.empty))
        checks[#checks+1]={"endpoint",a.negate(a.either(reserved,a.eq(c.member,c.host))),parameter="host"}
        if kind=="move" then
            checks[#checks+1]={"different",a.negate(a.eq(a.get(c.member,link.field),c.host)),parameter="host"}
        end
        extend(checks,link.requires)
    end
    container.checks(link,kind,c,op,checks)
    extend(checks,op.requires)
    return checks
end

local function publication(link,kind,op,c)
    local event=op.event or link.name.."."..({attach="attached",detach="detached",move="moved"})[kind]
    local fields=link.key..":ref host:ref"
    local values={c.member,c.host or c.previous}
    if kind=="move" then
        fields=fields.." previous:ref"
        values[3]=c.previous
    end
    if op.evidence then
        fields=fields.." "..op.evidence.params
        extend(values,op.evidence.values(c))
    end
    return D.fact(event,fields),a.emit(event,unpack(values))
end

local function operation(link,kind,op,record)
    local name=op.name or link.name.."."..kind
    local params=link.key..":ref"
    local c={member=a.arg(link.key),previous=a.var("attachment.previous")}
    if kind~="detach" then
        c.host=a.arg("host")
        params=params.." host:ref"
    end
    if op.params then params=params.." "..op.params end
    local steps={a.let("attachment.previous",a.get(c.member,link.field))}
    if op.prepare then extend(steps,op.prepare(c)) end
    local writes=inheritance.writes(link,c.member,c.host)
    writes[#writes+1]=a.set(c.member,link.field,c.host or link.empty)
    container.write(link,kind,c,writes)
    if op.writes then extend(writes,op.writes(c)) end
    local fact,emit=publication(link,kind,op,c)
    steps[#steps+1]=a.batch(writes)
    steps[#steps+1]=emit
    local key=require("lua.symbol").name(name,"Action")
    record[kind]={action=key,event=fact.name,allowed=key..".allowed"}
    return D.compose({definitions={fact}},R.action(name,{
        params=params,requires=requirements(link,kind,op,c),apply=steps,settle=true,public=op.public,privateByDefault=true,
    }))
end

local function call(name)
    return function(...) return a.invoke(name,...) end
end

local function expose(fragment,link,record)
    local queries={"host","hostAt","origin","originAt","isAttached","isAttachedAt","members","indexed"}
    for _,key in ipairs(queries) do
        record[key]=link.name.."."..key
        fragment[key]=call(record[key])
    end
    if link.order then record.membersAt=link.name..".membersAt" end
    if #link.follow>0 then
        record.refresh=link.name..".refresh"
        fragment.assign=function(host,field,value) return inheritance.assign(link,host,field,value) end
    end
    fragment.allowed={}
    for _,key in ipairs({"attach","move","detach"}) do
        local op=record[key]
        if op then
            fragment[key]=call(op.action)
            fragment.allowed[key]=call(op.allowed)
        end
    end
    for _,key in ipairs({"membersAt","binding","refresh","release","releaseAt"}) do
        if record[key] then fragment[key]=call(record[key]) end
    end
    if fragment.releaseAt and fragment.membersAt then
        function fragment.releaseHosts(hosts,at)
            local item,cutoff=a.var("attachment.host"),a.var("attachment.cutoff")
            return a.when(true,{
                a.let("attachment.cutoff",at),
                a.each(hosts,"attachment.host",{
                    fragment.releaseAt(fragment.membersAt(item,cutoff),cutoff),
                }),
            })
        end
    end
    return fragment
end

function M.define(name,spec)
    local field=spec.field or name..".host"
    local unbound=assert(spec.unbound,"expected a reserved unattached reference")
    local link={name=name,field=field,detach=spec.detach or {},empty=a.ref(unbound),key=spec.member or "member",
        requires=spec.requires,order=spec.order}
    local record={field=field,unbound=unbound,member=link.key}
    inheritance.define(link,spec,record)
    if spec.container then container.define(link,spec.container,record) end
    local base={fields={{field,"ref",unbound}},expose={[field]=spec.visibility},records={Attachment={[name]=record}}}
    local attach=operation(link,"attach",spec.attach or {},record)
    local detach=operation(link,"detach",link.detach,record)
    local move=spec.move and operation(link,"move",spec.move,record) or {}
    local fragment=D.compose(base,queries(link),attach,detach,move,lifetime(link,record))
    return expose(fragment,link,record)
end
return require("lua.authoring.arguments").exports("S.Attachment.",M)
