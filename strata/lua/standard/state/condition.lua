-- A predicate over one subject's fields supplies live and historical reads.
-- Only an explicit comparison boundary can turn a state into an occurrence.
local sequence=require("lua.sequence")
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.symbol")
local quantity=require("lua.standard.state.quantity")
local M={}

local function predicate(where,subject)
    local fields,seen={},{}
    local current=where(function(input) return a.get(subject,quantity.field(input)) end)
    -- A builder can discard a tentative read. Only the returned expression
    -- supplies dependencies for observation and mandatory reconsideration.
    a.visit({current},function(node)
        if node.op~="get" then return end
        local name=S.name(node.name,"Field")
        if not seen[name] then
            fields[#fields+1]=name
            seen[name]=true
        end
    end)
    assert(#fields>0,"expected a subject field")
    return current,fields
end

-- Opaque queries and actor context could silently mix current and prior state.
local pure={int=true,bool=true,ref=true,eq=true,lt=true,between=true,add=true,sub=true,mul=true,
    div=true,min=true,max=true,abs=true,count=true,contains=true,["and"]=true,["or"]=true,["not"]=true}

-- Reuse the authored expression. Only field reads change their time.
local function historical(node,at,subject)
    if type(node)~="table" then return node end
    if node.op=="get" then
        assert(node.inputs[1]==subject,"condition fields must use the provided reader")
        return a.at(at,subject,node.name)
    end
    assert(pure[node.op] or node.op=="and_then","condition requires subject-local field expressions")
    local copy={}
    for key,value in pairs(node) do
        if key=="inputs" or key=="steps" then
            local terms={}
            for i,item in ipairs(sequence(value,"condition expressions")) do terms[i]=historical(item,at,subject) end
            copy[key]=terms
        else copy[key]=value end
    end
    return copy
end

local function comparison(test,at,signal)
    local item,since=a.arg("subject"),a.arg("since")
    local before,after=a.var("before"),a.var("after")
    return D.procedure(signal..".observe","subject:ref since:event",{
        a.let("before",at(a.id(item),since)),a.let("after",test(item)),
        a.when(a.negate(a.eq(before,after)),{a.emit(signal,item,before,after,since)}),
    })
end

function M.define(name,spec)
    local subject=a.arg("subject")
    local current,watch=predicate(assert(spec.where,"missing condition"),subject)
    local prior=historical(current,a.arg("at"),subject)
    local signal=name..".changed"
    local test=S.define("Query",name,{params="subject:ref",returns="bool",watch=watch})
    local at=S.define("Query",name..".at",{params="subject:id at:event",returns="bool"})
    local r={test=name,at=at.name,changed=signal,observe=signal..".observe",watch=watch}
    local q={records={Condition={[name]=r}},test=test,at=at,changed=signal,definitions={
        D.query(test,test.params,"bool",current),D.query(at,at.params,"bool",prior),
        D.fact(signal,"subject:ref before:bool after:bool since:event"),
        comparison(test,at,signal),
    }}
    function q.matching(items)
        local item=a.var("condition.subject")
        return a.filter(items,"condition.subject",test(item))
    end
    function q.observe(item,since) return a.invoke(r.observe,item,since) end
    return q
end
return require("lua.authoring.arguments").exports("S.Condition.",M)
