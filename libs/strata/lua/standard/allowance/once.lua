-- Reserve one opportunity per subject and boundary before opening a choice.
-- A decision consumes or cancels only its own reservation, even across replay.
local a=require("lua.author")
local D=require("lua.standard.definition")
local scope=require("lua.standard.allowance.scope")
local O={}
local subject,token=a.arg("subject"),a.arg("token")
local claim,source=a.arg("claim"),a.arg("source")
local zero=a.opening()

local function finish(name,slot,spent,consume)
    local key=consume and ".consumed" or ".cancelled"
    return D.procedure(name..(consume and ".consume" or ".cancel"),"subject:ref token:event",{
        a.guard(a.invoke(name..".pending",subject,token),"inactive reservation"),
        a.set(subject,slot,zero),a.set(subject,spent,consume),
        a.emit(name..key,a.id(subject),token,
            a.event_arg(name..".reserve",token,"claim"),a.event_arg(name..".reserve",token,"source")),
    })
end

function O.define(name,spec)
    local boundary=assert(scope.boundary(spec),"reservation requires a boundary")(subject)
    local slot,period,spent=name..".token",name..".period",name..".spent"
    local held=a.get(subject,slot)
    local current=a.eq(a.get(subject,period),boundary)
    local unused=a.both(a.eq(held,zero),a.negate(a.get(subject,spent)))
    local ready=a.both(scope.active(boundary),a.either(a.negate(current),unused))
    local valid=a.both(scope.active(boundary),a.both(current,a.both(a.negate(a.eq(token,zero)),a.eq(held,token))))
    local params="subject:ref token:event"
    return {
        fields={{slot,"event",0},{period,"event",0},{spent,"bool",false}},
        definitions={
            D.fact(name..".reserved","subject:id token:event claim:event source:event boundary:event"),
            D.fact(name..".consumed","subject:id token:event claim:event source:event"),
            D.fact(name..".cancelled","subject:id token:event claim:event source:event"),
            D.query(name..".available","subject:ref","bool",ready),
            D.query(name..".pending",params,"bool",valid),
            D.procedure(name..".reserve","subject:ref claim:event source:event",{
                a.guard(ready,"opportunity already reserved"),
                a.guard(a.negate(a.eq(claim,zero)),"missing claim"),
                a.set(subject,period,boundary),a.set(subject,slot,a.anchor()),a.set(subject,spent,false),
                a.emit(name..".reserved",a.id(subject),a.anchor(),claim,source,a.get(subject,period)),
            },"event",a.anchor()),
            finish(name,slot,spent,true),finish(name,slot,spent,false),
        },
        records={Once={[name]={available=name..".available",pending=name..".pending",consumed=name..".consumed"}}},
    }
end
return require("lua.authoring.arguments").exports("S.Once.",O)
