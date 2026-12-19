-- An action that succeeds proves it has a completion. Its own execution
-- gate can omit outcomes requiring its absence. Every other gate stays intact.
local S=require("lua.symbol")
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local possible=require("lua.standard.targets.completion").possible

local function check(name,entry,i)
    for key in pairs(entry) do
        assert(key=="reason" or key=="when" or key=="winner" or key=="exhausted",
            name.." unexpected outcome field "..key)
    end
    local reason,when,winner=entry.reason,entry.when,entry.winner
    local path=name.." outcome "..i
    assert(S.is(reason),path.." expected a reason")
    if when==nil and S.is(reason,"Query") then when=reason() end
    assert(when~=nil,path.." expected a condition")
    assert(winner==nil or (S.is(winner,"Query") and winner.params=="" and winner.returns=="ref"),
        path.." expected a winner query")
    local action=entry.exhausted
    if action then
        assert(S.is(action,"Action") and action.domain,path.." expected a finite action")
        assert(S.is(reason,"Query") and reason.returns=="bool" and reason.params=="" and entry.when~=nil,
            path.." expected an unbound condition and its predicate")
    end
    return {when=when,exhausted=action,steps={a.assign("result.code",i)}}
end

local function compile(preview,result,checks,definitions)
    local defs={preview(result.name,checks,result)}
    for _,def in ipairs(definitions) do defs[#defs+1]=def end
    for _,gate in ipairs(result.gates) do
        local remaining={}
        for _,test in ipairs(checks) do
            if test.exhausted~=gate.action then remaining[#remaining+1]=test end
        end
        defs[#defs+1]=preview(gate.query.name,remaining,gate.query)
    end
    return {definitions=defs}
end

return function(preview)
    return function(name,entries)
        local checks,outcomes,gates,defs={},{},{},{}
        local replies={}
        for i,entry in ipairs(sequence(entries,name.." outcomes")) do
            local test=check(name,entry,i)
            local action=test.exhausted
            if action then
                if not replies[action] then
                    local reply=action.completion or S.define("Query",action.name..".possible",{params="",returns="bool"})
                    replies[action]=reply
                    if not action.completion then defs[#defs+1]=D.query(reply,"","bool",possible(action,"execution")) end
                    local query=S.define("Query",name..".before."..action.name,{params="",returns="int"})
                    gates[#gates+1]={action=action,query=query}
                end
                local value=a.and_then(test.when,a.negate(replies[action]()))
                defs[#defs+1]=D.query(entry.reason,"","bool",value)
                test.when=entry.reason()
            end
            outcomes[i]={reason=entry.reason,winner=entry.winner,exhausted=action}
            checks[i]=test
        end
        assert(#checks>0,name.." requires outcomes")
        return S.executable("Query",name,{params="",returns="int",outcomes=outcomes,gates=gates,
            build=function(self) return compile(preview,self,checks,defs) end})
    end
end
