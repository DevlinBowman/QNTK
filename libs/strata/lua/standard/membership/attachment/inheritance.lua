-- Compile borrowed fields once for binding, transfer and release. A designated
-- host write can update its direct dependents in the same native batch.
local a=require("lua.author")
local S=require("lua.symbol")
local sequence=require("lua.sequence")
local M={}

local function source(value)
    if type(value)=="function" then return value end
    assert(type(value)=="string" or S.is(value,"Field"),"expected a release field or builder")
    return function(item) return a.get(item,value) end
end

function M.define(link,spec,record)
    local seen={[link.field]=true}
    local rules,fields={},{}
    for i,rule in ipairs(sequence(spec.follow or {},"inherited fields")) do
        local field=S.name(rule.field,"Field")
        local from=rule.from or rule.field
        assert(not seen[field],"duplicate inherited field")
        seen[field]=true
        rules[i]={field=rule.field,from=from,release=source(rule.release)}
        fields[i]={field=field,from=S.name(from,"Field")}
        if type(rule.release)~="function" then fields[i].release=S.name(rule.release,"Field") end
    end
    if #rules>0 then record.follow=fields end
    link.follow=rules
end

function M.writes(link,member,host)
    local writes={}
    for _,rule in ipairs(link.follow) do
        local value
        if host then value=a.get(host,rule.from)
        else value=rule.release(member) end
        writes[#writes+1]=a.set(member,rule.field,value)
    end
    return writes
end

function M.assign(link,host,field,value)
    local key=S.name(field,"Field")
    local target,nextValue=a.var("inherit.host"),a.var("inherit.value")
    local changes={}
    for _,rule in ipairs(link.follow) do
        if S.name(rule.from,"Field")==key then
            changes[#changes+1]=a.set(a.var("inherit.member"),rule.field,nextValue)
        end
    end
    assert(#changes>0,"field is not inherited")
    return a.when(true,{
        a.let("inherit.host",host),a.let("inherit.value",value),
        a.batch({
            a.set(target,field,nextValue),
            a.each(a.invoke(link.name..".indexed",target),"inherit.member",changes),
        }),
    })
end
return M
