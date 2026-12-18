-- Schedule one renewable deadline per subject using the clock's occurrence history as the time source.
-- A due bucket is frozen for delivery. Recheck it after each reaction and disarm before publishing.
local a=require("lua.author")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")

local boundary=require("lua.standard.time.scheduling.boundary")

local function construct(name,spec)
    local clock=assert(spec.clock,"duration requires a clock")
    local channel=boundary.new(spec)
    local field=name..".due"
    local subject,ticks=a.arg("subject"),a.arg("ticks")
    local due=a.get(subject,field)
    local now=channel.count(subject)
    local public=spec.export or {}
    for key,value in pairs(public) do
        assert((key=="start" or key=="cancel" or key=="remaining") and type(value)=="boolean",
            "invalid duration export "..key)
    end
    local start=R.action(name..".start",{
        params="subject:ref ticks:int",public=public.start==true,
        requires={{"positive",a.lt(0,ticks),parameter="ticks"},
            {"range",a.negate(a.lt(a.sub(2147483647,now),ticks)),parameter="ticks"}},
        apply={a.set(subject,field,a.add(now,ticks))},
    })
    local cancel=R.action(name..".cancel",{
        params="subject:ref",public=public.cancel==true,
        requires={{"active",a.lt(0,due),parameter="subject"}},apply={a.set(subject,field,0)},
    })
    local remaining=D.query(name..".remaining","subject:ref","int",a.max(0,a.sub(due,now)))
    local expired=name..".expired"
    local book=boundary.timer({
        fields={{field,"int",0}},
        records={Duration={[name]={clock=clock.name,stage=spec.stage,scope=spec.scope,edge=spec.edge,signal=channel.name,field=field}}},
        definitions={D.fact(expired,"subject:ref boundary:event"),
            public.remaining and D.export(remaining) or remaining},
        rules={boundary.listen(name..".expire",channel,field,function(item)
            return {a.set(item,field,0),a.emit(expired,item,a.anchor())}
        end)},
    },start,cancel,remaining)
    book.expired=expired
    return book
end
return require("lua.authoring.arguments").call("S.Time.duration",construct)
