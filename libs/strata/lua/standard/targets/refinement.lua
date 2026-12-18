-- A conditional refinement chooses between two filters of the same binding.
-- Compile both questions from the same pair, with one decision per lookup.
local a=require("lua.author")
local S=require("lua.standard.symbols")
local filters=require("lua.standard.selection.filter")
local M={}

local function branch(name,yes,no,single)
    local kind=single and "bool" or "list"
    local params="enabled:bool origin:ref source:ref"..(single and " item:ref" or "")
    local function candidates(filter)
        return filters.candidates(filter,a.arg("origin"),a.arg("source"),single and a.arg("item") or nil)
    end
    return S.executable("Query",name,{returns=kind,build=function(self)
        local enabled=a.arg("enabled")
        local initial=false
        if not single then initial=a.empty() end
        return {kind="query",name=self.name,declaration=self,params=params,result=kind,body={
            a.let("result",initial),
            a.when(enabled,{a.assign("result",candidates(yes))}),
            a.when(a.negate(enabled),{a.assign("result",candidates(no))}),
            a.finish(a.var("result")),
        }}
    end})
end

function M.define(name,spec)
    local allowed={base=true,yes=true,no=true,input=true,test=true}
    for key in pairs(spec) do assert(allowed[key],"unknown refinement field "..tostring(key)) end
    local base,yes,no=spec.base,spec.yes,spec.no
    assert(S.is(base,"Selector") and base.items and not base.work,"expected a filter to refine")
    assert(filters.refines(yes,base) and filters.refines(no,base),"expected a refinement of "..base.name)
    assert(S.is(spec.test,"Query") and spec.test.returns=="bool","expected a boolean target context test")
    assert(type(spec.input)=="string" and spec.input~="","expected a target context input")
    local prefix="TargetPolicy."..name
    return S.define("TargetPolicy",name,{base=base,yes=yes,no=no,test=spec.test,input=spec.input,
        items=branch(prefix..".items",yes,no,false),matches=branch(prefix..".matches",yes,no,true)})
end

local function registered(base,selectors,selected)
    assert(S.is(selected,"Selector") and selectors and selectors[selected.name]==selected,
        "unregistered target refinement")
    assert(filters.refines(selected,base),"expected a refinement of "..base.name)
    return selected
end

function M.link(scope,item,base,selectors,refinements)
    local selected=refinements and refinements[base]
    if selected==nil or selected==base then return base end
    if S.is(selected) then return registered(base,selectors,selected) end
    local policy=type(selected)=="table" and selected.policy
    assert(S.is(policy,"TargetPolicy") and policy.base==base,"invalid target refinement")
    registered(base,selectors,policy.yes)
    registered(base,selectors,policy.no)
    assert(type(selected.printed)=="boolean","expected printed target decision")
    local path="policies."..item.name
    local rule=scope:lower({policy=policy,input=policy.input,test=policy.test,
        items=policy.items,matches=policy.matches},path)
    rule.base=base.name
    return selected.printed and policy.yes or policy.no,rule
end

function M.candidates(rule,context,origin,source,item)
    local enabled=a.invoke(rule.test,context.read(rule.input))
    if item then return a.invoke(rule.matches,enabled,origin,source,item) end
    return a.invoke(rule.items,enabled,origin,source)
end
return M
