-- Measure distinct proposals at fixed catalog size as unrelated live state grows.
-- The scan mode keeps a matching reference rule to separate query planning from runtime overhead.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local library=assert(arg[1])
local scan=arg[2]=="scan"

local function game(extra)
    local book=dofile("../../examples/strata/rulebook/game.lua")
    local function add(e)
        e.id=#book.entities+1
        book.entities[e.id]=e
    end
    for i=1,24 do add{spot=true,x=2} end
    for i=1,24,2 do add{location=7+i,present=true} end
    for i=1,extra do add{x=i} end
    for i=1,5000 do book.definitions[#book.definitions+1]=D.ability("Extra"..i,"",{}) end
    if scan then
        for i,d in ipairs(book.definitions) do
            if d.name=="Blockers" then
                local c=a.var("candidate")
                local blocks=a.both(a.invoke("Permanent",c),a.negate(a.get(c,"tiny")))
                local present=a.eq(a.get(c,"location"),a.arg("to"))
                local pool=a.filter(a.entities(),"candidate",a.both(blocks,present))
                book.definitions[i]=D.query("Blockers","to:ref","list",pool)
            end
        end
    end
    return S.open(library,book)
end

local function bench(s,items,early,warm)
    local samples={}
    for run=1,8 do
        if not warm then s:clear_lookups() end
        collectgarbage()
        local start=os.clock()
        local results=s:probe(1,items,0)
        samples[run]=(os.clock()-start)*1000
        for i,v in ipairs(results) do
            if early then assert(v.reason=="Move.check.subject")
            elseif i%2==0 then assert(v.status=="allowed")
            else assert(v.reason=="Move.check.occupancy") end
        end
    end
    table.sort(samples)
    return (samples[4]+samples[5])/2
end

local commands,queries,invalid={},{},{}
for i=1,24 do
    commands[i]={command="Step",args={3,7+i}}
    queries[i]={query="Move.allowed",args={3,7+i}}
    invalid[i]={command="Step",args={5,7+i}}
end
for _,extra in ipairs({0,256,1024}) do
    local s=game(extra)
    local before=s:save()
    local cmd=bench(s,commands)
    local hover=bench(s,commands,false,true)
    local qry=bench(s,queries)
    local blocked=bench(s,invalid,true)
    assert(s:save()==before)
    print(("%s +%d entities, median ms for 24   command %.3f   query %.3f   early stop %.3f   warm %.3f")
        :format(scan and "scan" or "book",extra,cmd,qry,blocked,hover))
end
