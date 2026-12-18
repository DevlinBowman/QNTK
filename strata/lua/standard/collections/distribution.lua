-- Assign equal shares from one ordered supply in a synchronous transaction.
-- The game owns the effect of delivering an item to a recipient.
local sequence=require("lua.sequence")
local a=require("lua.author")
local Symbol=require("lua.symbol")
local D=require("lua.standard.definition")
local C=require("lua.standard.collections")
local R=require("lua.standard.rulebook")
local M={}
local recipient=a.var("share.recipient")
local supply,roster=a.var("share.items"),a.var("share.recipients")
local index,quota=a.var("share.index"),a.var("share.quota")

local function distinct(list)
    return a.eq(a.count(list),a.count(a.unique(list)))
end

local function requirements(spec,items,people,n)
    local checks={}
    for _,check in ipairs(sequence(spec.requires or {},"requirements")) do checks[#checks+1]=check end
    checks[#checks+1]={"recipients",a.both(a.lt(0,a.count(people)),distinct(people))}
    checks[#checks+1]={"live",C.allLive(people)}
    checks[#checks+1]={"supply",a.between(n,0,a.div(a.count(items),a.count(people)))}
    local used=a.take(items,a.mul(n,a.count(people)))
    checks[#checks+1]={"items",a.both(distinct(used),C.allLive(used))}
    if spec.accepts then
        local invalid=a.filter(people,"share.recipient",a.negate(spec.accepts(recipient,n)))
        checks[#checks+1]={"accepts",a.eq(0,a.count(invalid))}
    end
    return checks
end

-- Preflight and delivery traverse the same assignment schedule. A later
-- delivery can still be refused by a live operation or an intervention.
local function schedule(order,items,people,n,steps)
    local visit={
        a.assign("share.index",a.add(index,1)),
        a.let("share.item",a.nth(supply,index)),
        unpack(steps),
    }
    local distribute
    if order=="roundRobin" then
        distribute=a.times(quota,{a.each(roster,"share.recipient",visit)})
    else
        distribute=a.each(roster,"share.recipient",{a.times(quota,visit)})
    end
    return {
        a.let("share.recipients",people),a.let("share.quota",n),
        a.let("share.items",a.take(items,a.mul(quota,a.count(roster)))),
        a.let("share.index",0),distribute,
    }
end

local item=a.var("share.item")
local function compatible(name,spec,order,params,n)
    local valid=a.var("share.valid")
    local check=spec.canAssign(recipient,item,index)
    local visit={a.when(valid,{a.assign("share.valid",check)})}
    local steps=schedule(order,spec.items,spec.recipients,n,visit)
    table.insert(steps,1,a.let("share.valid",true))
    steps[#steps+1]=a.finish(valid)
    return {kind="query",name=name..".compatible",params=params,result="bool",body=steps}
end

local function delivery(record,spec,params,n)
    local visit={}
    for _,step in ipairs(sequence(spec.apply(recipient,item,index),"program steps")) do visit[#visit+1]=step end
    local origin=a.arg("share.origin")
    visit[#visit+1]=a.emit(record.assigned,origin,index,recipient,item)
    local steps=schedule(record.order,spec.items,spec.recipients,n,visit)
    steps[#steps+1]=a.emit(record.completed,origin,roster,supply,quota)
    return D.procedure(record.delivery,"share.origin:event "..params,steps)
end

local function inputs(input)
    local spec={}
    for k,v in pairs(input) do spec[k]=v end
    assert(input.items and input.recipients,"distribution requires items and recipients")
    spec.recipients=C.items(input.recipients)
    spec.items=C.items(input.items)
    return spec
end

function M.define(reference,input)
    local name=Symbol.name(reference,"Action")
    local spec=inputs(input)
    local order=spec.order or "roundRobin"
    assert(order=="roundRobin" or order=="blocks","invalid distribution order")
    local params=spec.params or ""
    assert(type(spec.apply)=="function","missing assignment effect")
    local n=spec.perRecipient or 1
    local record={order=order,allowed=name..".allowed",delivery=name..".deliver",
        assigned=name..".assigned",completed=name..".completed"}
    local checks=requirements(spec,spec.items,spec.recipients,n)
    local args={}
    for _,key in ipairs(D.parameters(params)) do args[#args+1]=a.arg(key) end
    local defs={
        delivery(record,spec,params,n),
        D.fact(record.assigned,"distribution:event index:int recipient:ref item:ref"),
        D.fact(record.completed,"distribution:event recipients:list items:list perRecipient:int"),
    }
    if spec.canAssign then
        local query=compatible(name,spec,order,params,n)
        defs[#defs+1]=query
        checks[#checks+1]={"assignment",a.invoke(query.name,unpack(args))}
    end
    local operation=R.action(reference,{
        params=params,public=spec.public,privateByDefault=true,requires=checks,
        apply={a.guard(a.attempt(record.delivery,a.anchor(),unpack(args)),"distribution denied")},
    })
    local library=D.compose(operation,{records={Distribution={[name]=record}},definitions=defs})
    library.assigned,library.completed=record.assigned,record.completed
    library.allowed,library.distribute=operation.allowed,operation.invoke
    return library
end

return require("lua.authoring.arguments").exports("S.Distribution.",M)
