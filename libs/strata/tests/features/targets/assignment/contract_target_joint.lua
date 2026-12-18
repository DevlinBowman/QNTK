-- A later destination depends on both independent choices. Prove a complete
-- route exists before a paid declaration can reserve either of them.
local S=require("lua.standard")
local a=require("lua.author")
local C=require("tests.contracts.check")
local T,define=S.Targets,S.Symbols.define
local member=define("Concept","Member")
local plain=define("Selector","Candidate",{result=member})
local tail=define("Selector","Destination",{result=member,anchor=member})
local start,other=T.bind("start",plain),T.bind("other",plain)
local graph=S.Symbols.catalog()
local action=define("Action","Deliver")
local fields=S.Definitions()
local ticket=S.Payment.Cost("Ticket",{balance=fields:field("tokens","int",0)})
local function pool(_,ctx)
    if ctx.anchor then return a.list(ctx.anchor) end
    return a.get(a.actor(),ctx.input.name)
end
local target=T.bind("destination",tail,{anchor=start,exclude=other})
local command=T.command(graph,action,{targets={start,other,target},items=pool,
    costs={ticket(1)},apply={a.set(a.actor(),"arrived",true)}})
local fixture=require("tests.contracts.pools")
local D=require("lua.standard.definition")
local setup=D.command("Assign","a:ref b:ref",{
    a.set(a.actor(),"start",a.get(a.arg("a"),"members")),
    a.set(a.actor(),"other",a.get(a.arg("b"),"members")),
    a.set(a.actor(),"tokens",2),
})
local game=graph:compile(S.compose({entities=fixture.entities,definitions={setup,fixture.setup},
    fields={{"start","list",0},{"other","list",0},{"members","list",0},{"arrived","bool",false}}},
    fields:library(),command))
local s=require("lua.strata").open(arg[1],game)
local row=s:record("Targets",action.id)
C.command(s,1,"Setup",{})

local function possible(first,second)
    local starts,seen={},{}
    for _,x in ipairs(first) do
        for _,y in ipairs(second) do
            if x~=y and not seen[x] then
                starts[#starts+1]=x
                seen[x]=true
            end
        end
    end
    return starts
end

local function compare(i,j,expected)
    local branch=s:fork()
    C.command(branch,1,"Assign",{i,j})
    local before=branch:save()
    C.list("complete prefixes",select(2,T.choices(branch,1,row,{})),expected)
    C.equal("deferred verdict",T.check(branch,1,row,{}).ok,#expected>0)
    local ok=T.submit(branch,1,row,{})
    if #expected==0 then
        assert(not ok and not branch:pending(1))
        C.equal("no charge",#branch:events("Payment.committed"),0)
        return C.unchanged("impossible assignment",branch,before)
    end
    assert(ok)
    C.list("paid prefixes",branch:pending(1).choices,expected)
    assert(branch:answer(1,branch:pending(1),expected[1]))
    local nextChoice=branch:pending(1)
    assert(nextChoice.choices[1]~=expected[1] and branch:answer(1,nextChoice,nextChoice.choices[1]))
    C.list("anchored destination",branch:pending(1).choices,{expected[1]})
    assert(branch:answer(1,branch:pending(1),expected[1]))
    C.equal("charge once",#branch:events("Payment.committed"),1)
    assert(branch:get(1,"tokens")==1 and branch:get(1,"arrived")==1)
    if i==2 and j==3 then C.recover(branch) end
end

for i,left in ipairs(fixture.pools) do
    for j,right in ipairs(fixture.pools) do compare(i,j,possible(left,right)) end
end
