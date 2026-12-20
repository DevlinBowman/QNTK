-- Build zones and directed relationships as ordinary rulebook fragments. Only named exports reach abilities.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local Symbol=require("lua.symbol")
local field=require("lua.standard.membership.field")
local placement=require("lua.standard.membership.placement")
local operations=require("lua.standard.membership.operations")
local M={}

local function install(zone,spec)
    zone.actions={}
    local public=spec.export or {}
    local calls={}
    local requirements=spec.requires or {}
    local function query(key,definition)
        calls[key]=public[key] and D.export(definition) or definition
        table.insert(zone.definitions,calls[key])
    end
    local function action(key,params,checks,steps)
        local extra=requirements[key] or {}
        for i=#extra,1,-1 do table.insert(checks,1,extra[i]) end
        local name=zone.name.."."..key
        if Symbol.is(zone.owner) and Symbol.is(zone.accepts) and (key==zone.add or key==zone.remove) then
            name=Symbol.executable("Action",name,{inputs={zone.owner,zone.accepts},params=params,
                build=function() return zone.actions[key] end})
        end
        local part=R.action(name,{params=params,requires=checks,
            apply=steps,public=public[key]==true})
        zone.actions[key],calls[key]=part,part.operation
        for _,def in ipairs(part.definitions) do table.insert(zone.definitions,def) end
    end
    local owner,member=a.arg("owner"),a.arg("member")
    local inverse=a.owners(zone.field,member)
    query("members",D.query(zone.name..".members","owner:ref","list",a.get(owner,zone.field)))
    query("owners",D.query(zone.name..".owners","member:ref","list",inverse))
    query("contains",D.query(zone.name..".contains","owner:ref member:ref","bool",a.has_member(zone.field,owner,member)))
    if zone.exclusive then
        query("assigned",D.query(zone.name..".assigned","member:ref","bool",a.assigned(zone.field,member)))
    end
    if zone.grid then placement.install(zone,query,action) end
    operations.install(zone,action)
    for key,value in pairs(public) do
        assert(calls[key] and type(value)=="boolean","invalid export "..zone.name.."."..key)
    end
    for key in pairs(requirements) do
        assert(calls[key] and calls[key].kind=="procedure","unknown action "..zone.name.."."..key)
    end
    zone.calls=calls
    return zone
end

local function declare(kind,name,spec,zone)
    zone.name=name
    zone.field=spec.field or name..".members"
    zone.capacity=spec.capacity and spec.capacity~=0 and spec.capacity or 65536
    zone.fields={field(zone.field,zone)}
    zone.expose={[zone.field]=spec.visibility}
    zone.facts = {
        entered = D.fact(zone.entered, "owner:ref member:ref"),
        left = D.fact(zone.left, "owner:ref member:ref"),
    }
    zone.definitions = {zone.facts.entered, zone.facts.left}
    zone.records={[kind]={[name]={field=zone.field,capacity=zone.capacity,exclusive=zone.exclusive,
        owner=zone.owner and Symbol.name(zone.owner,"Concept"),accepts=zone.accepts and Symbol.name(zone.accepts,"Concept"),
        grid=zone.grid and zone.grid.name,slot=zone.slot,
        entered=zone.entered,left=zone.left}}}
    return install(zone,spec)
end

function M.zone(name,spec)
    return declare("Zone",name,spec,{
        owner=spec.owner,accepts=spec.accepts,exclusive=spec.exclusive or name,
        grid=spec.grid,slot=spec.grid and name..".cell",
        add="add",remove="remove",entered=name..".entered",left=name..".left",
    })
end

function M.relationship(name,spec)
    local link=declare("Relationship",name,spec,{
        owner=spec.from,accepts=spec.to,
        exclusive=spec.exclusive,
        add="attach",remove="detach",entered=name..".attached",left=name..".detached",
    })
    link.allowed={}
    for key,call in pairs(link.calls) do
        if call.kind=="query" then
            call.declaration=Symbol.define("Query",call.name,{params=call.params,returns=call.result})
            link[key]=call.declaration
        else
            local action=link.actions[key]
            local decision=action.decision
            decision.declaration=Symbol.define("Query",decision.name,{params=decision.params,returns=decision.result})
            link[key],link.allowed[key]=action.invoke,decision.declaration
        end
    end
    return link
end
return require("lua.authoring.arguments").exports("S.Relationship.",M)
