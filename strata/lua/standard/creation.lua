-- Compile explicit inheritance from a registered template or a live subject.
-- Resolve eligibility before allocation and initialize new bindings before publication.
local a=require("lua.author")
local C=require("lua.standard.collections")
local R=require("lua.standard.rulebook")
local E=require("lua.standard.creation.evidence")
local sequence=require("lua.sequence")
local M={library=E.library,inspect=E.inspect,catalog=require("lua.standard.creation.catalog")}
local terms={template=true,copy=true,model=true,origin=true,controller=true,params=true,requires=true,
    accepts=true,inherit=true,initial=true,install=true,enter=true,public=true}

local function append(out,items)
    for _,item in ipairs(sequence(items or {},"creation steps")) do out[#out+1]=item end
end

local function basis(spec,checks)
    assert((spec.copy~=nil)~=(spec.template~=nil),"choose one template or live copy source")
    if spec.copy then return spec.copy,spec.model or 0 end
    assert(not spec.model,"template key supplies the model")
    local key=assert(spec.template.key,"missing template key")
    local candidates=a.lookup(assert(spec.template.field,"missing template index"),key)
    checks[#checks+1]={"templateKey",a.lt(0,key),reason="invalid template key"}
    checks[#checks+1]={"template",a.eq(a.count(candidates),1),reason="missing or ambiguous template"}
    return a.nth(candidates,1),key
end

local function initialize(spec,source,model)
    local c={basis=a.var("creation.basis"),controller=a.var("creation.controller"),
        model=a.var("creation.model"),origin=a.var("creation.origin"),instance=a.var("creation.instance")}
    local body={
        a.let("creation.basis",source),a.let("creation.controller",spec.controller or a.controller()),
        a.let("creation.origin",spec.origin or a.id(c.controller)),a.let("creation.model",model),
        a.let("creation.instance",a.create()),
    }
    local fields=sequence(spec.inherit or {},"inherited fields")
    local initial=spec.initial and spec.initial(c) or {}
    sequence(initial,"initial fields")
    if #fields+#initial>0 then body[#body+1]=C.copy(c.basis,c.instance,fields,initial) end
    if spec.install then append(body,spec.install(c)) end
    body[#body+1]=E.publish(c,spec.copy~=nil)
    if spec.enter then append(body,spec.enter(c)) end
    return body,c.instance
end

function M.define(name,spec)
    for key in pairs(spec) do assert(terms[key],"unknown creation term "..tostring(key)) end
    local checks={}
    append(checks,spec.requires)
    local source,model=basis(spec,checks)
    if spec.accepts then append(checks,spec.accepts(source)) end
    local body,item=initialize(spec,source,model)
    local action=R.action(name,{
        params=spec.params,requires=checks,apply=body,settle=true,public=spec.public,privateByDefault=true,
        result="ref",value=item,
    })
    local key=require("lua.symbol").name(name,"Action")
    action.records={Creation={[key]={kind=spec.copy and "copy" or "template",inherit=spec.inherit or {},
        index=spec.template and spec.template.field,allowed=key..".allowed"}}}
    return action
end
return require("lua.authoring.arguments").exports("S.Creation.",M)
