-- Compare two equal-sized batches with and without a public outcome join.
-- Retain a headless regression for the supported workload. Probe larger sizes separately.
local a=require("lua.author")
local C=require("lua.standard.content")
local D=require("lua.standard.definition")
local engine=require("lua.strata")
local function game(n,join)
    local entities={}
    for id=1,n do entities[id]={id=id} end
    local batch=D.procedure("Batch","",{
        a.each(a.entities(),"item",{a.emit("Credit",a.var("item"),1)}),
    })
    local book={entities=entities,definitions={
        D.export(D.scope(batch,"action")),
        D.context(D.fact("Credit","item:ref amount:int"),{item={role="subject"},amount={role="quantity"}}),
        D.fact("Sum","unit:ref total:int"),
        D.export(D.procedure("Report","unit:ref total:int",{a.emit("Sum",a.arg("unit"),a.arg("total"))})),
        D.command("Start","",{a.invoke("Compare")}),
    }}
    local x=C.capture("x",a.invoke("Batch"))
    local y=C.capture("y",a.invoke("Batch"))
    local steps={x:run(),y:run()}
    if join then
        local pairs=x:outcomes("Credit"):join(y:outcomes("Credit"))
        steps[3]=pairs:each("pair",function(left,right)
            return {a.invoke("Report",left.first:role("subject"),a.add(left:sum(),right:sum()))}
        end)
    end
    return C.install(book,D.ability("Compare","",steps))
end

local function measure(n,join,required)
    local base=engine.open(arg[1],game(n,join))
    local samples={}
    for i=1,5 do
        local s=base:fork()
        local before=s:save()
        local start=os.clock()
        local ok,accepted,why=pcall(s.submit,s,1,"Start",{})
        samples[i]=(os.clock()-start)*1000
        if not ok or not accepted then
            assert(before==s:save(),"partial state after failed batch")
            local message=tostring(why or accepted)
            assert(message:find("execution budget exhausted",1,true),message)
            assert(not required, "grouped reporting exceeded budget for "..n.." subjects")
            return "budget exhausted"
        end
        assert(#s:events("Credit")==n*2)
        local sums=s:events("Sum")
        assert(#sums==(join and n or 0))
        for id,event in ipairs(sums) do
            local row=s:inputsAt(event,"Sum")
            assert(row.unit==id and row.total==2)
        end
    end
    table.sort(samples)
    return ("%.3f ms"):format(samples[3])
end

if arg[2]=="--check" then
    measure(512,true,true)
    return
end

print("subjects per batch, capture only, capture + join and report")
for _,n in ipairs({4,8,16,24,32,48,64,128,256,512,1024,2048}) do print(n,measure(n,false),measure(n,true)) end
