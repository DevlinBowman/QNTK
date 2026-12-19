-- Canonicalize reference observations with native list operations. A group
-- identity separates its parts and must be disjoint from observed members.
local a=require("lua.author")
local S=require("lua.symbol")
local sequence=require("lua.sequence")
local current,ordered,result=a.var("observed"),a.var("ordered"),a.var("key")
local item=a.var("item")
local M={}

local function append(value)
    return a.assign("key",a.append(result,value))
end

local function collection(mode,value,marker)
    local steps={a.assign("observed",value)}
    if marker then
        steps[#steps+1]=a.guard(a.negate(a.any(current,"entry",a.contains(a.var("groups"),a.var("entry")))),"ambiguous observation separator")
    end
    local items=current
    if mode~="sequence" then
        steps[#steps+1]=a.assign("ordered",a.empty())
        steps[#steps+1]=a.each(current,"item",{
            a.assign("ordered",a.merge_ids(ordered,a.list(item))),
        })
        items=ordered
        if mode=="multiset" then
            local member=a.var("member")
            items=a.flat_refs(ordered,"member",a.filter(current,"item",a.eq(item,member)))
        end
    end
    steps[#steps+1]=a.each(items,"item",{append(item)})
    return steps
end

local function part(row,marker)
    local mode,value
    for key,v in pairs(row) do
        if key~="when" then
            assert(not mode and (key=="identity" or key=="sequence" or key=="set" or key=="multiset"),
                "expected one observation policy")
            mode,value=key,v
        end
    end
    assert(mode,"missing observation")
    if mode=="identity" then
        local body={append(value)}
        if marker then table.insert(body,1,a.guard(a.negate(a.contains(a.var("groups"),value)),"ambiguous observation separator")) end
        return body
    end
    return collection(mode,value,marker)
end

function M.key(name,spec)
    for k in pairs(spec) do assert(k=="owner" or k=="each" or k=="parts" or k=="subject","unknown observation field "..k) end
    local group=spec.each and a.var("group")
    local rows=sequence(group and spec.parts(group) or spec.parts,"observations")
    assert(#rows>0 and (group or #rows==1),"multiple observations require a group identity")
    local body={a.let("key",spec.subject and a.list(spec.subject) or a.empty()),a.let("observed",a.empty()),a.let("ordered",a.empty())}
    local steps={}
    for _,row in ipairs(rows) do
        if group then steps[#steps+1]=append(group) end
        local add=part(row,group)
        if row.when~=nil then steps[#steps+1]=a.when(row.when,add)
        else for _,step in ipairs(add) do steps[#steps+1]=step end end
    end
    if group then
        body[#body+1]=a.let("groups",spec.each)
        body[#body+1]=a.each(a.var("groups"),"group",steps)
    else for _,step in ipairs(steps) do body[#body+1]=step end end
    body[#body+1]=a.finish(result)
    return S.executable("Query",name,{params="",returns="list",owner=spec.owner,
        build=function(self)
            return {kind="query",name=name,declaration=self,params="",result="list",body=body}
        end})
end

-- Count matching prior samples plus the current observation. The existing
-- history query owns event indexing, interval semantics and retention.
function M.visits(name,spec,reduce)
    for k in pairs(spec) do
        assert(k=="owner" or k=="event" or k=="by" or k=="match" or k=="since" or k=="field"
            or k=="key" or k=="during","unknown visit field "..k)
    end
    local key=spec.key
    assert(S.is(key,"Query") and key.params=="" and key.returns=="list","expected an observation query")
    local event=S.name(spec.event)
    local field=assert(spec.field,"expected a recorded observation")
    local query=reduce(name,"",{
        event=event,by=spec.by,match=spec.match,since=spec.since,during=spec.during,reduce="count",
        where=function(row) return a.eq(row:field(field),a.var("current")) end,
    },1,spec.by and a.let("current",key()))
    if not spec.by then table.insert(query.body,1,a.let("current",key())) end
    return S.executable("Query",name,{params="",returns="int",owner=spec.owner,key=key,
        sample=event,field=field,build=function(self)
            return {kind="query",name=name,declaration=self,params="",result="int",body=query.body}
        end})
end
return M
