-- Compare the previous per-candidate fork strategy and the native batch on the same rulebook.
-- Timings include Lua marshalling. Only agreement and isolation are asserted.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local game=dofile("../../examples/strata/rulebook/game.lua")
game.entities[3].flight=true
local s=S.open(arg[1],D.compose(game,{definitions={D.command("Tick","",{})}}))
local moves,queries={},{}
for i=1,24 do
    local args={3,i%2==0 and 6 or 7}
    moves[i]={command="Step",args=args}
    queries[i]={query="Move.allowed",args=args}
end

local function forks()
    local allowed=0
    for _,c in ipairs(moves) do
        if s:fork():submit(1,c.command,c.args) then allowed=allowed+1 end
    end
    return allowed
end

local function probe(items)
    local allowed=0
    for _,v in ipairs(s:probe(1,items)) do if v.ok then allowed=allowed+1 end end
    return allowed
end

local function measure(fn,items)
    local samples={}
    for i=1,9 do
        s:clear_lookups()
        collectgarbage()
        local start=os.clock()
        assert(fn(items)==#moves/2)
        samples[i]=(os.clock()-start)*1000
    end
    table.sort(samples)
    return samples[5]
end

local function report()
    local before=s:save()
    local old=measure(forks)
    local actions=measure(probe,moves)
    local rules=measure(probe,queries)
    assert(before==s:save())
    print(("%d rows, %d candidates, median ms   fork %.3f   commands %.3f   queries %.3f")
        :format(s:size(),#moves,old,actions,rules))
end

report()
for i=1,1000 do assert(s:submit(1,"Tick",{})) end
report()
