-- A feasible first pick must leave a complete chain. Compare the engine
-- with exhaustive triples, allowing the first and third slots to coincide.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local pools=require("tests.contracts.pools")
local T=S.Targets
local define=S.Symbols.define
local unit=define("Concept","Unit")
local group=define("Selector","Group",{result=unit})
local first=T.bind("first",group)
local middle=T.bind("middle",group,{exclude=first})
local last=T.bind("last",group,{exclude=middle})
local function items(_,ctx)
    return a.get(a.arg(ctx.input.name.."Pool"),"members")
end
local plan=T.define{targets={first,middle,last},items=items,defer=false,
    context="firstPool:ref middlePool:ref lastPool:ref"}
local defs={pools.setup,D.query("Possible",plan.context,"bool",plan:available{controller=a.actor()})}
local route=plan:install{route="Chain",definitions=defs,params=plan.context,
    commit=function() return {} end}
local session=require("lua.strata").open(arg[1],{fields=pools.fields,entities=pools.entities,definitions=defs})
C.command(session,1,"Setup",{})

local function starts(left,center,right)
    local out,seen={},{}
    for _,x in ipairs(left) do
        for _,y in ipairs(center) do
            for _,z in ipairs(right) do
                if x~=y and y~=z and not seen[x] then
                    seen[x]=true
                    out[#out+1]=x
                end
            end
        end
    end
    return out
end
local before=session:save()
for i,left in ipairs(pools.pools) do
    for j,center in ipairs(pools.pools) do
        for k,right in ipairs(pools.pools) do
            local args={i,j,k}
            local expected=starts(left,center,right)
            local _,actual=T.choices(session,1,route,args)
            C.list("feasible starts",actual,expected,args)
            C.equal("chain possible",session:query(1,"Possible",args),#expected>0 and 1 or 0,args)
        end
    end
end
C.unchanged("all projections",session,before)

-- The same dependency can be supplied by a spatial anchor. The first two
-- units have neighbors but only one of them leads to a second live step.
local neighbor=define("Selector","Neighbor",{result=unit,anchor=unit})
local second=T.bind("second",neighbor,{anchor=first})
local third=T.bind("third",neighbor,{anchor=second,exclude=first})
local function paths(selector,ctx)
    if selector==group then return a.list(a.ref(1),a.ref(2)) end
    return a.get(ctx.anchor,"links")
end
-- A later input can have two separate predecessors. Once the anchor is
-- known, excluding its only destination must constrain the other choice.
local function mixed()
    local other=T.bind("other",group)
    local dest=T.bind("dest",neighbor,{anchor=first,exclude=other})
    local function pool(_,ctx)
        if ctx.anchor then return a.list(ctx.anchor) end
        return a.list(a.ref(1),a.ref(2))
    end
    local p=T.define{targets={first,other,dest},items=pool}
    local defs={}
    local row=p:install{route="Pick",definitions=defs,commit=function() return {} end}
    local s=require("lua.strata").open(arg[1],{entities={{id=1},{id=2}},definitions=defs})
    for id=1,2 do
        C.list("preserve anchored destination",select(2,T.choices(s,1,row,{},{first=id})),{3-id})
        C.equal("cannot exclude destination",T.check(s,1,row,{},{first=id,other=id,dest=id}).ok,false)
        C.equal("valid combination",T.check(s,1,row,{},{first=id,other=3-id,dest=id}).ok,true)
    end
end
mixed()

local graph=S.Symbols.catalog()
local walk=define("Action","Walk")
local command=T.command(graph,walk,{items=paths,targets={first,second,third},
    apply={a.emit("Walked",first,second,third)}})
local game=graph:compile(S.compose({fields={{"links","list",0}},entities={{id=1},{id=2},{id=3}},
    definitions={D.fact("Walked","x:ref y:ref z:ref"),D.command("Link","",{
        a.set(a.ref(1),"links",a.list(a.ref(3))),a.set(a.ref(2),"links",a.list(a.ref(1))),
    }),D.command("Loop","",{
        a.set(a.ref(1),"links",a.list(a.ref(2))),a.set(a.ref(2),"links",a.list(a.ref(1))),
    })}},command))
local s=require("lua.strata").open(arg[1],game)
local row=s:record("Targets",walk.id)
C.equal("no complete path",T.check(s,1,row,{}).ok,false)
C.command(s,1,"Loop",{})
C.equal("no return to start",T.check(s,1,row,{}).ok,false)
C.list("only backtracking paths",select(2,T.choices(s,1,row,{})),{})
C.command(s,1,"Link",{})
local explicit=s:fork()
local binding={}
assert(T.submit(s,1,row,{}))
for _,id in ipairs({2,1,3}) do
    local key,options=T.choices(explicit,1,row,{},binding)
    C.list("anchored path",options,{id})
    s=C.recover(s)
    local prompt=s:pending(1)
    C.equal("same step",prompt.name,key)
    C.list("same pool",prompt.choices,options)
    assert(s:answer(1,prompt,id))
    binding[key]=id
end
assert(T.submit(explicit,1,row,{},binding))
for _,state in ipairs({s,explicit}) do
    local receipt=C.only(C.recover(state),"Walked")
    C.list("same path",{receipt.x,receipt.y,receipt.z},{2,1,3})
end
