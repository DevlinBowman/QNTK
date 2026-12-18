-- Ensure malformed arrays fail before any constructor can silently drop an Ability or a check.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local R=require("lua.standard.rulebook")
local a=require("lua.author")
local lib=arg[1]
local function reject(make,part)
    local seen
    local ok,reports=S.check(lib,make,function(report) seen=report end)
    assert(not ok and seen==reports[1] and seen.code=="compile.authoring",part)
    assert(seen.message:find(part,1,true),seen.message)
end
local function gap(first,last) return {first,[3]=last} end
local function action(checks,steps)
    return D.compose({entities={{id=1}}},R.action("Act",{params="target:ref",requires=checks,apply=steps or {}}))
end
local missing={name="target",concept="Permanent",parameter="target"}
local always={"before",true}
local guard=a.guard(false,"blocked")
reject(function() return action({},{a.when(false,{}, {guard})}) end,"no fallback branch")
reject(function() return action(gap(always,missing)) end,"entry at 2")
reject(function() return action({always,extra=missing}) end,"unexpected key extra")
reject(function() return action({},gap(guard,guard)) end,"action steps")
reject(function() return D.ability("Test","",gap(guard,guard)) end,"program steps")
reject(function()
    return {entities={{id=1}},definitions={D.ability("Test","",{a.when(true,gap(guard,guard))})}}
end,"nested steps")
reject(function()
    return {entities={{id=1}},definitions={{kind="ability",name="Raw",body=gap(guard,a.finish())}}}
end,"program steps")
reject(function() return action({{"old",name="new",test=true}}) end,"named or positional")
reject(function() return action({{"key",true,false}}) end,"unexpected requirement position")
local ok,reports=S.check(lib,action({missing}))
assert(not ok and reports[1].constraint=="Permanent" and reports[1].requirement=="target")
local named={name="ready",test=false}
local assessment=R.assessment("Ready","",{named})
local book=D.compose(action({named}),assessment)
local s=S.open(lib,book)
assert(s:query(1,"Act.allowed",{1})==0 and s:query(1,"Ready.allowed",{})==0)
assert(named[1]==nil and named.test==false)

reject(function() return D.compose({entities={{id=1}}},nil) end,"rulebook fragments")
reject(function() return a.list(a.ref(1),nil) end,"list items")
reject(function() return action({{name="test",test=true,conecpt="Missing"}}) end,"conecpt")
reject(function() return action({{name="test",concept="Permanent"}}) end,"missing parameter")
assert(not pcall(s.probe,s,1,gap({query="Ready.allowed"},{query="Ready.allowed"})))
assert(not pcall(s.query,s,1,"Act.allowed",gap(1,1)))
