-- A list modifier reports the ordered result and only the bindings
-- that added a new member. Repeated grants do not create new claims.
local a=require("lua.author")
local S=require("lua.standard")
local C=require("tests.contracts.check")
local one,two,three=a.ref(1),a.ref(2),a.ref(3)
local layer={operation="include",bindings=function() return a.list(one,two,three) end,
    value=function(item) return a.get(item,"member") end}
local function build(rule)
    return S.Modifiers.define("Grants",{target=one,base=a.list(one),result="list",layers={rule}})
end
C.rejects("standing contributions",build,{operation="include",bindings=layer.bindings,kind=1})
local grant=build(layer)
local work=S.Modifiers.define("Jobs",{target=one,base=a.work_items("newest"),result="event_list",layers={}})
local D=require("lua.standard.definition")
local game=S.compose({entities={{id=1,member=2},{id=2,member=1},{id=3,member=2}},
    fields={{"member","ref",1}},definitions={
        D.procedure("Job","",{}),D.command("Post","",{},"event",a.enqueue(one,"Job")),
    }},grant,work)
local s=require("lua.strata").open(arg[1],game)
local before=s:save()
C.list("direct result",s:query_items(1,"Grants",{}),{1,2})
local result,contributors,claims=grant.inspect(s,1,{},true)
C.list("inspected result",result,{1,2})
C.list("first effective grant",contributors,{1})
C.list("no claims",claims,{})
C.list("without explanation",grant.inspect(s,1,{},false),{1,2})
C.unchanged("read only",s,before)
local id=assert(s:submit(1,"Post",{}))
C.list("pending events",work.inspect(s,1,{}),{id})
result[1]=3
C.list("detached",grant.inspect(s,1,{}),{1,2})
C.recover(s)
