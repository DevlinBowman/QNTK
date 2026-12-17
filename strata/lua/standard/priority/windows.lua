-- Nest response windows by their opening occurrence. The latest pending work
-- identifies when the current window is empty, even after copies or withdrawals.
local a=require("lua.author")
local D=require("lua.standard.definition")

local function opening(w)
    local signal=a.arg("signal")
    return D.procedure(w.enter,"signal:event",{
        a.let("previous",a.opening()),
        a.when(w.open,{a.assign("previous",w.signal)}),
        a.when(a.negate(a.eq(signal,a.var("previous"))),{
            a.set(w.scope,w.frameKey,a.publish(w.opened,signal,w.frame)),
            a.set(w.scope,w.depthKey,a.add(w.depth,1)),
        }),
    })
end

-- Close drained parents together, stopping at the first surviving sibling.
local function closure(w)
    return D.procedure(w.leave,"",{
        a.guard(w.closing,"window has pending work"),
        a.times(w.depth,{
            a.when(w.closing,{
                a.let("closed",w.frame),
                a.set(w.scope,w.frameKey,a.event_arg(w.opened,w.frame,"parent")),
                a.set(w.scope,w.depthKey,a.sub(w.depth,1)),
                a.emit(w.closed,a.var("closed")),
            }),
        }),
    })
end

return function(name,spec)
    local w={scope=assert(spec.scope),frameKey=spec.frame or name..".frame",depthKey=spec.depth or name..".depth",
        enter="Open"..name,leave="Close"..name,opened=name.."Opened",closed=name.."Closed"}
    w.frame=a.get(w.scope,w.frameKey)
    w.depth=a.get(w.scope,w.depthKey)
    w.open=a.lt(0,w.depth)
    w.hasWork=a.earlier(w.frame,a.work_at(1))
    w.closing=a.both(w.open,a.negate(w.hasWork))
    w.signal=a.event_arg(w.opened,w.frame,"signal")
    w.abort=a.when(w.open,{a.set(w.scope,w.frameKey,a.opening()),a.set(w.scope,w.depthKey,0)})
    w.library={
        fields={{w.frameKey,"event",0},{w.depthKey,"int",0}},
        definitions={
            D.fact(w.opened,"signal:event parent:event"),D.fact(w.closed,"frame:event"),
            opening(w),closure(w),
        },
    }
    return w
end
