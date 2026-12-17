-- Compare an authored two-target route against complete legal assignments.
-- Check that the first choice, continuation, submission and receipt agree.
local S=require("lua.standard")
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local fixture=require("tests.contracts.pools")
local assignments=require("tests.contracts.assignments")
local T=S.Targets
local define=S.Symbols.define
local member=define("Concept","Member")
local first=define("Selector","Left",{result=member})
local second=define("Selector","Right",{result=member})
local lead=T.bind("lead",first)
local function pool(selector)
    return a.get(a.arg(selector==first and "left" or "right"),"members")
end
local plan=T.define{context="left:ref right:ref",items=pool,defer=false,
    targets={lead,T.bind("next",second,{exclude=lead})}}
local book={fields=fixture.fields,entities=fixture.entities,definitions={
    fixture.setup,D.fact("Chosen","first:ref second:ref"),
    D.query("Possible",plan.context,"bool",plan:available{controller=a.actor()}),
}}
local route=plan:install{route="Pair",params=plan.context,definitions=book.definitions,
    commit=function(_,intent)
        return {a.emit("Chosen",a.nth(intent,1),a.nth(intent,2))}
    end,
}
local s=require("lua.strata").open(arg[1],book)
C.command(s,1,"Setup",{})
local before=s:save()

local function checkPair(args,x,y,valid)
    local binding={lead=x,next=y}
    C.equal("pair permission",T.check(s,1,route,args,binding).ok,valid,args)
    local branch=s:fork()
    local result=T.submit(branch,1,route,args,binding)
    C.equal("pair admission",result~=nil,valid,args)
    if not valid then return C.unchanged("rejected pair",branch,before) end
    local row=C.only(branch,"Chosen")
    C.list("committed pair",{row.first,row.second},{x,y},args)
end

local function compare(args,left,right)
    local tree=assignments({},{items=left,count=1},{items=right,count=1})
    local _,starts=T.choices(s,1,route,args)
    C.list("viable starts",starts,tree and tree.choices or {},args)
    C.equal("pair available",s:query(1,"Possible",args),tree and 1 or 0,args)
    for x=1,4 do
        local node=tree and tree.branches[x]
        local _,choices=T.choices(s,1,route,args,{lead=x})
        C.list("viable continuations",choices,node and node.choices or {},args)
        for y=1,4 do
            checkPair(args,x,y,not not (node and node.branches[y]))
        end
    end
end
for i,left in ipairs(fixture.pools) do
    for j,right in ipairs(fixture.pools) do compare({i,j},left,right) end
end
C.unchanged("pair projections",s,before)
C.recover(s)
