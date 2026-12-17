-- A clock keeps one handle to its innermost deferred edge. Each immutable
-- receipt links to its parent, so resumption never searches earlier visits.
local a=require("lua.author")
local D=require("lua.standard.definition")
local R={}

function R.install(clock,layout,defs,routes,fields)
    if not next(layout.exits) then return end
    local name=clock.name
    local key=name..".returnFrame"
    local top=a.get(clock.subject,key)
    local fact=name..".deferred"
    local current=a.get(clock.subject,clock.field)
    local active=a.negate(a.eq(top,a.opening()))
    fields[#fields+1]={key,"event",0}
    defs[#defs+1]=D.fact(fact,"boundary:event parent:event at:int destination:int")
    defs[#defs+1]=D.query(key,"","event",top)
    defs[#defs+1]=D.guarded_query(name..".canResume","","bool",active,
        a.eq(current,a.event_arg(fact,top,"at")),false)
    defs[#defs+1]=D.fact(name..".abandoned","frame:event")
    defs[#defs+1]=D.procedure(name..".abandon","",{
        a.guard(a.negate(a.get(clock.subject,name..".transitioning")),"clock transition in progress"),
        a.when(active,{
            a.let("previous",top),a.set(clock.subject,key,a.opening()),
            a.emit(name..".abandoned",a.var("previous")),
        }),
    })
    for _,stage in ipairs(layout.stages) do
        if layout.targets[stage.name] then
            routes[#routes+1]=D.route(name..".resume",stage.code,name..".enter."..stage.name)
        end
    end
end

function R.select(clock,layout,branch,steps)
    local name=clock.name
    local key=name..".returnFrame"
    local fact=name..".deferred"
    local top=a.get(clock.subject,key)
    local frame=a.var("clock.frame")
    if branch.resume then
        steps[#steps+1]=a.let("clock.frame",top)
        steps[#steps+1]=a.set(clock.subject,key,a.event_arg(fact,frame,"parent"))
        local code=a.event_arg(fact,frame,"destination")
        return code,a.dispatch(name..".resume",code),frame
    end
    if branch.defer then
        local at=layout.index[branch.defer.at].code
        local target=layout.index[branch.defer.to].code
        steps[#steps+1]=a.let("clock.frame",a.publish(fact,a.invoke(name..".boundary"),top,at,target))
        steps[#steps+1]=a.set(clock.subject,key,frame)
    end
    return layout.index[branch.to].code,a.invoke(name..".enter."..branch.to),branch.defer and frame or a.opening()
end

function R.inspect(session,name,frame)
    if not frame or frame==0 then return end
    local row=session:occurrence(frame)
    assert(row.name==name..".deferred","expected deferred clock edge")
    local function stage(code) return session:record(name..".index",tostring(code)).name end
    local edge=row.inputs
    return {event=frame,boundary=edge.boundary,parent=edge.parent,at=stage(edge.at),to=stage(edge.destination)}
end

return R
