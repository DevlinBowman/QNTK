-- Independently aggregate three sources by first appearance. Repeated
-- contributions, negative totals and empty sides must never multiply rows.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Content=require("lua.standard.content")
local C=require("tests.contracts.check")
local groups={"intersection","left","difference"}
local function report(x,y,z)
    local total=x:sum()
    C.equal("reuse total",x:sum(),total)
    local weight=y:sum(function(row) return row:field("weight") end)
    return {a.invoke("Record",x.keys[1],x:count(),total,y:count(),weight,z:count(),z:sum())}
end
local function ability(mode,third)
    local steps,rows={},{}
    for i=1,3 do
        local key="source"..i
        local call=Content.capture(key,a.invoke("Log",a.var(key..".item"),i))
        local step,outcomes=call:collect("Logged",a.arg(key),key..".item")
        steps[i],rows[i]=step,outcomes
    end
    local missing,reason=rows[1]:each("skip",function() return nil end)
    C.equal("missing outcome",missing,nil)
    C.equal("missing outcome reason",reason,"missing outcome steps")
    local plan=rows[1]:group():join(rows[2],{mode=mode}):join(rows[3],{mode=third})
    local empty,why=plan:each("skip",function() return nil,"invalid response" end)
    C.equal("unbuilt group",empty,nil)
    C.equal("propagated error",why,"invalid response")
    steps[4]=assert(plan:each("bucket",report))
    return D.ability("Compare","source1:list source2:list source3:list",steps)
end

local function action(name,params,steps)
    return D.export(D.scope(D.procedure(name,params,steps),"action"))
end
local function list(ids)
    local refs={}
    for i,id in ipairs(ids) do refs[i]=a.ref(id) end
    return a.list(unpack(refs))
end
local cases={
    {{3,1,3,2,4,1},{1,3,1,3,3},{4,3,3,3}},
    {{},{1,2},{3}},{{4,1,1},{},{}},{{1,3,2},{1,1,1},{1,2,2,2}},
}
local function game(mode,third)
    local sig="id:ref n:int x:int m:int y:int k:int z:int"
    local who,i=a.arg("who"),a.arg("i")
    local defs={
        D.context(D.fact("Logged","who:ref n:int weight:int"),{
            who={role="subject"},n={role="quantity"},weight={},
        }),
        action("Log","who:ref i:int",{a.emit("Logged",who,a.sub(i,2),a.add(5,i))}),
        D.fact("Total",sig),
        D.export(D.procedure("Record",sig,{
            a.emit("Total",a.arg("id"),a.arg("n"),a.arg("x"),a.arg("m"),a.arg("y"),a.arg("k"),a.arg("z")),
        })),
    }
    for j,items in ipairs(cases) do
        local run=a.invoke("Compare",list(items[1]),list(items[2]),list(items[3]))
        defs[#defs+1]=D.command("Compare"..j,"",{run})
    end
    local setup={entities={{id=1},{id=2},{id=3},{id=4}},definitions=defs}
    return require("lua.strata").open(arg[1],Content.install(setup,ability(mode,third)))
end

local function count(items,key)
    local n=0
    for _,id in ipairs(items) do if id==key then n=n+1 end end
    return n
end
local function includes(mode,n)
    if mode=="left" then return true end
    if mode=="difference" then return n==0 end
    return n>0
end
local function verify(s,items,mode,third)
    local seen,expected={},0
    local events=s:events("Total")
    for _,id in ipairs(items[1]) do
        local x,y,z=count(items[1],id),count(items[2],id),count(items[3],id)
        if not seen[id] and includes(mode,y) and includes(third,z) then
            expected=expected+1
            local event=assert(events[expected])
            C.list("grouped evidence",s:entry(s:position(event)).args,{id,x,-x,y,7*y,z,z},{mode,third,id})
        end
        seen[id]=true
    end
    C.equal("group cardinality",#events,expected)
    C.equal("one call per contribution",#s:events("Logged"),#items[1]+#items[2]+#items[3])
end
for _,mode in ipairs(groups) do
    for _,third in ipairs(groups) do
        local base=game(mode,third)
        for j,items in ipairs(cases) do
            local s=base:fork()
            C.command(s,1,"Compare"..j,{})
            verify(C.recover(s),items,mode,third)
        end
    end
end
