-- A response changes a key input and pauses. Every later match must still
-- use the original projection, even for batches that used to exceed the budget.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("lua.standard.content")
local S=require("lua.strata")
local size=128

local function book()
    local entities={}
    for i=1,size do entities[i]={id=i} end
    local batch=D.procedure("Batch","",{
        a.each(a.entities(),"item",{a.emit("Credit",a.var("item"),1)}),
    })
    return {entities=entities,definitions={
        D.export(D.scope(batch,"action")),
        D.context(D.fact("Credit","item:ref amount:int"),{item={role="subject"},amount={role="quantity"}}),
        D.fact("Summary","revision:int total:int"),
        D.export(D.procedure("Report","revision:int total:int",{
            a.emit("Summary",a.arg("revision"),a.arg("total")),
        })),
        D.export(D.procedure("Pause","",{a.discard(a.prompt("resume",a.actor(),0,1))})),
        D.command("Start","",{a.invoke("Compare")}),
    }}
end

local x,y=C.capture("x",a.invoke("Batch")),C.capture("y",a.invoke("Batch"))
local left,right=x:outcomes("Credit"),y:outcomes("Credit")
local revision=a.var("revision")
local function distinct(row) return revision,row:role("subject") end
local function duplicate() return revision end
local function compare(by)
    local plan=left:join(right,{by=by})
    local report=plan:each("pair",function(l,r)
        return {
            a.invoke("Report",l.keys[1],a.add(l:sum(),r:sum())),
            a.when(a.eq(revision,0),{a.assign("revision",1),a.invoke("Pause")}),
        }
    end)
    return D.ability("Compare","",{a.let("revision",0),x:run(),y:run(),report})
end

local function verify(by,groups,total)
    local s=S.open(arg[1],C.install(book(),compare(by)))
    assert(s:submit(1,"Start",{}) and #s:events("Summary")==1)
    s=s:restore(s:save())
    assert(s:answer(1,s:pending(1),1))
    local events=s:events("Summary")
    assert(#events==groups and #s:events("Credit")==size*2)
    for _,event in ipairs(events) do
        local row=s:inputsAt(event,"Summary")
        assert(row.revision==0 and row.total==total)
    end
    assert(s:save()==s:replay():save())
end
verify(distinct,size,2)
verify(duplicate,1,size*2)

local function reject(steps,message)
    local ability=D.ability("Compare","",steps)
    local ok,why=pcall(function() S.open(arg[1],C.install(book(),ability)) end)
    assert(not ok and tostring(why):find(message,1,true),tostring(why))
end
local mixed=left:join(right,{rightBy=function(row) return row:role("quantity") end})
reject({x:run(),y:run(),mixed:each("bad",function() return {} end)},"incompatible outcome keys")
local index=a.index_events("table",left.items,"row",{a.var("row")})
reject({x:run(),index,a.discard(a.var("table"))},"use an event index projection")
reject({x:run(),a.index_events("table",left.items,"row",{a.empty()})},"expected scalar outcome key")
reject({x:run(),a.index_events("table",left.items,"row",{a.invoke("Pause"),1})},"read only")
