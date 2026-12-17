-- Fold finite grants over an incoming quantity in registration order. Projection
-- shares the consumption calculation while leaving counters and evidence alone.
local a=require("lua.author")
local D=require("lua.standard.definition")
local watch=require("lua.standard.watch")
local P={occurrence=require("lua.standard.occurrence_prevention")}
local item,left,used=a.var("grant"),a.var("left"),a.var("used")

local function spend(name,spec,remaining)
    return {
        a.let("identity",a.id(item)),
        a.let("source",a.get(item,"bindingOrigin")),
        a.let("before",left),
        a.assign("left",a.sub(left,used)),
        a.when(a.lt(0,used),{a.set(item,spec.remaining,a.sub(remaining,used))}),
        a.when(a.eq(remaining,0),{a.retire(item)}),
        a.when(a.live(item),watch.consume(item)),
        a.emit(name..".used",a.anchor(),a.var("identity"),a.var("source"),a.var("before"),used,left),
    }
end

local function visit(name,spec,apply,work)
    local remaining=a.get(item,spec.remaining)
    local relevant=a.lt(0,left)
    if spec.chargeOnZero then relevant=a.either(relevant,a.lt(0,a.get(item,"uses"))) end
    local eligible=true
    if spec.applies then eligible=spec.applies(item,left) end
    local change=apply and spend(name,spec,remaining) or {a.assign("left",a.sub(left,used))}
    local consume={
        a.guard(a.negate(a.lt(remaining,0)),"negative prevention capacity"),
        a.let("used",a.min(left,remaining)),unpack(change),
    }
    local accept=a.when(eligible,consume)
    if spec.workField then
        local scope=a.get(item,spec.workField)
        accept=a.when(a.either(a.eq(scope,a.opening()),a.eq(scope,work)),{accept})
    end
    local consider=a.when(relevant,{accept})
    if not apply then return {consider} end
    -- Earlier use receipts can synchronously withdraw a later binding.
    return {a.when(a.live(item),{
        a.when(watch.applies(item,spec.kind,spec.target),{consider}),
    })}
end

local function fold(name,spec,apply,work)
    local pool=watch.match(spec.kind,spec.target,"candidate")
    local body={
        a.let("left",spec.amount),
        a.guard(a.negate(a.lt(left,0)),"negative prevention request"),
    }
    if spec.workField and not work then
        body[#body+1]=a.let("wards",pool)
        pool=a.var("wards")
        work=a.var("scope")
        body[#body+1]=a.let("scope",a.opening())
        body[#body+1]=a.when(a.lt(0,a.count(pool)),{a.assign("scope",a.work_of(a.anchor()))})
    end
    body[#body+1]=a.each(pool,"grant",visit(name,spec,apply,work))
    return body
end

function P.define(name,spec)
    assert(spec.kind and spec.target and spec.amount and spec.remaining,"incomplete prevention")
    assert(spec.chargeOnZero==nil or type(spec.chargeOnZero)=="boolean","invalid charge policy")
    local params=spec.params or ""
    local preview=name..".preview"
    local meta={preview=preview,receipt=name..".used",chargeOnZero=spec.chargeOnZero==true}
    local defs={
        D.fact(meta.receipt,"request:event binding:id source:id before:int used:int after:int"),
        D.procedure(name,params,fold(name,spec,true),"int",left),
    }
    local function project(query,signature,work)
        local body=fold(name,spec,false,work)
        if work then table.insert(body,1,a.guard(a.has_work(work),"inactive prevention scope")) end
        body[#body+1]=a.finish(left)
        defs[#defs+1]={kind="query",name=query,params=signature,result="int",body=body}
    end
    project(preview,params)
    if spec.workField then
        meta.workField,meta.previewAt=spec.workField,name..".previewAt"
        project(meta.previewAt,params.." occurrence:event",a.arg("occurrence"))
    end
    return {definitions=defs,records={Prevention={[name]=meta}}}
end
return require("lua.authoring.arguments").exports("S.Prevention.",P)
