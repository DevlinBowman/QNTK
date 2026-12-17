-- Select a single live Watch before a proposal spends permissions or mutates
-- state. Merge global and target registrations in original binding order.
local a=require("lua.author")
local D=require("lua.standard.definition")
local W=require("lua.standard.watch")
local kind,targets=a.arg("kind"),a.arg("targets")
local selected=a.var("veto.winner")

local function winner(name,scope)
    local candidates=a.var("veto.candidates")
    local function pool(subject) return W.match(kind,subject,"candidate") end
    return {kind="query",name=name,params="kind:int targets:list",result="list",body={
        a.let("veto.candidates",pool(scope)),
        a.each(targets,"veto.target",{
            a.assign("veto.candidates",a.merge_ids(candidates,pool(a.var("veto.target")))),
        }),
        a.finish(a.take(candidates,1)),
    }}
end

local function response(name,key,subjects,reason)
    local item=a.var("veto.binding")
    local source=a.var("veto.source")
    local apply={a.let("veto.binding",a.nth(selected,1)),
        a.let("veto.source",a.get(item,"bindingOrigin")),
        a.let("veto.registration",a.get(item,"boundAt"))}
    for _,step in ipairs(W.consume(item)) do apply[#apply+1]=step end
    apply[#apply+1]=a.emit(name,a.anchor(),key,subjects,a.id(item),source,a.var("veto.registration"))
    apply[#apply+1]=a.veto(source,reason)
    return a.when(a.has_value("watch",key),{
        a.let("veto.winner",a.invoke(name..".winner",key,subjects)),
        a.when(a.lt(0,a.count(selected)),apply),
    })
end

local function construct(name,spec)
    local function intervene(key,subjects)
        return response(name,key,subjects,assert(spec.reason))
    end
    local function protect(action,key,subjects)
        return D.intercept(action,intervene(key,subjects))
    end
    local fields="proposal:event kind:int targets:list binding:id source:id registration:event"
    local function inspect(session,receipt)
        local row=session:inputsAt(receipt,name)
        row.targets=session:items(row.targets)
        return row
    end
    return {protect=protect,intervene=intervene,inspect=inspect,definitions={winner(name..".winner",assert(spec.scope)),D.fact(name,fields)}}
end
return require("lua.authoring.arguments").call("S.Veto",construct)
