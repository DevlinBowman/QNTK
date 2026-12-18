-- Compare the cost of conditional totality with exclusivity alone. Keep the same
-- entities, declarations, writes and input count in both trials.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local field=require("lua.standard.membership.field")
local C=require("lua.standard.collections")
local one,two=a.ref(1),a.ref(2)
local function setup(n,required)
    local entities={}
    for id=1,n do entities[id]={id=id} end
    local s=S.open(arg[1],{entities=entities,fields={
        field("bag",{exclusive="Location"}),{"score","int",0},
        {"active","bool",false,requires=required and "Location" or nil},
    },definitions={
        D.command("Open","",{a.batch({a.set(one,"bag",a.entities()),
            a.each(a.entities(),"card",{a.set(a.var("card"),"active",true)})})}),
        D.command("Tick","",{a.set(one,"score",a.add(1,a.get(one,"score")))}),
        D.command("Move","",{C.swap(one,two,"bag")}),
    }})
    assert(s:submit(1,"Open",{}))
    return s
end

local function median(base,name,n)
    local samples={}
    for trial=1,5 do
        local s=base:fork()
        collectgarbage()
        local t=os.clock()
        for i=1,n do assert(s:submit(1,name,{})) end
        samples[trial]=(os.clock()-t)*1e6/n
        assert(s:revision()==n+1 and s:get(1,"bag")==base:get(1,"bag"))
    end
    table.sort(samples)
    return samples[3]
end

for _,n in ipairs({32,1024}) do
    for _,required in ipairs({false,true}) do
        local base=setup(n,required)
        print(("members %d, required %s, scalar %.2f us, batch %.2f us"):format(
            n,tostring(required),median(base,"Tick",2000),median(base,"Move",40)))
    end
end
