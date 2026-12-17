-- Compile scalar proposal rules carried by live members. Timing owns
-- reconsideration, while each physical member owns its accepted uses.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard.symbols")
local Selection=require("lua.standard.selection")
local sequence=require("lua.sequence")
local R={}
local target,amount,item=a.arg("target"),a.arg("amount"),a.arg("item")
local params="target:ref amount:int"
local signature=params.." item:ref"
local fields={value=true,optional=true,uses=true,when=true,declaration=true}

local function validate(term)
    for key in pairs(term) do assert(fields[key],"unknown replacement field "..key) end
    assert(term.value~=nil,"missing replacement value")
    assert(term.optional==nil or type(term.optional)=="boolean","invalid replacement choice")
    local n=term.uses
    assert(n==nil or type(n)=="number" and n>=1 and n<=2147483647 and n%1==0,"invalid replacement uses")
    assert(not term.declaration or S.is(term.declaration),"invalid replacement declaration")
end

local function eligible(self,name,term)
    local valid=self.policy.when
    if valid==nil then valid=true end
    if term.uses then valid=a.both(valid,a.lt(a.get(item,self.spent),term.uses)) end
    if term.when~=nil then valid=a.both(valid,term.when) end
    return D.query(name..".eligible",signature,"bool",valid)
end

local function decision(self,name,term,receipt)
    local steps={a.let("accepted",true)}
    if term.optional then steps=Selection.confirm(name..".accept",self.policy.chooser,"accepted") end
    steps[#steps+1]=a.let("result",amount)
    local take={a.assign("result",term.value)}
    if term.uses then take[#take+1]=a.set(item,self.spent,a.add(a.get(item,self.spent),1)) end
    steps[#steps+1]=a.when(a.var("accepted"),take)
    steps[#steps+1]=a.emit(receipt,target,a.id(item),amount,a.var("result"),a.var("accepted"))
    return D.procedure(name,signature,steps,"int",a.var("result"))
end

function R:add(action,key,term)
    assert(not self.closed,"replacement book already compiled")
    local label=S.name(action,"Action")
    local rule=self.rules[label]
    assert(rule and (type(action)=="string" or rule.action==action),"unsupported replacement proposal")
    assert(type(key)=="number" and key%1==0 and key>0 and key<=2147483647,"invalid replacement key")
    assert(not self.keys[key],"duplicate replacement key")
    validate(term)
    local name=self.name.."."..key
    local check=eligible(self,name,term)
    local apply=decision(self,name,term,rule.receipt)
    check.declaration,apply.declaration=term.declaration,term.declaration
    local defs,routes=self.book.definitions,self.book.routes
    defs[#defs+1],defs[#defs+2]=check,apply
    routes[#routes+1]=D.route(rule.method,key,name)
    routes[#routes+1]=D.route(rule.method..".eligible",key,check.name)
    self.keys[key],rule.enabled=true,true
    if term.uses then self.limited=true end
    return {action=label,receipt=rule.receipt,uses=term.uses,spent=term.uses and self.spent or nil,
        optional=term.optional,definition=term.declaration and term.declaration.id}
end

local function proposal(self,method)
    local policy=self.policy
    local pool=a.filter(policy.bindings,"member",a.routed(method,policy.key(a.var("member"))))
    return self.timing.transform(method,self.profile,{
        params=params,result="int",initial=amount,bindings=pool,chooser=policy.chooser,limit=policy.limit,
        applies=function(binding,current)
            return a.dispatch(method..".eligible",policy.key(binding),target,current,binding)
        end,
        decide=function(binding,current)
            return a.dispatch(method,policy.key(binding),target,current,binding)
        end,
    })
end

function R:compile()
    assert(not self.closed,"replacement book already compiled")
    self.closed=true
    local defs,methods=self.book.definitions,{}
    if self.limited then self.book.fields={{self.spent,"int",0}} end
    for _,action in ipairs(self.actions) do
        local rule=self.rules[action.name]
        if rule.enabled then
            methods[action.name]=rule.method
            defs[#defs+1]=D.fact(rule.receipt,"target:ref member:id before:int after:int accepted:bool")
            defs[#defs+1]=proposal(self,rule.method)
        end
    end
    return self.book,methods
end

function R.new(timing,name,policy)
    assert(type(name)=="string" and name:match("^[%a_][%w_]*$"),"invalid replacement name")
    local terms={actions=true,bindings=true,key=true,chooser=true,profile=true,when=true,limit=true}
    for key in pairs(policy) do assert(terms[key],"unknown replacement policy "..key) end
    assert(policy.chooser and policy.bindings and type(policy.key)=="function","expected chooser, bindings and key")
    local profile=timing.define(policy.profile or {activation=timing.Proposal,execution=timing.Transform,
        ordering=timing.AffectedController,repetition=timing.OncePerProposal})
    assert(profile.activation==timing.Proposal,"expected proposal timing")
    local actions=sequence(policy.actions,"replaceable actions")
    local rules={}
    for _,action in ipairs(actions) do
        assert(S.is(action,"Action") and not rules[action.name],"invalid replacement action")
        rules[action.name]={action=action,method=name..".apply."..action.name,receipt=action.name..name}
    end
    return setmetatable({name=name,actions=actions,rules=rules,keys={},profile=profile,policy=policy,
        timing=timing,spent=name..".spent",book={definitions={},routes={}}},{__index=R})
end

function R.remaining(session,member,info)
    if info.uses then return info.uses-session:get(member,info.spent) end
end

return R
