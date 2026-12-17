-- Test catalog scale separately from novelty. Generate 5,000 compositions and check every invocation and recorded result.
local S = require("lua.strata")
local D = require("lua.standard.definition")
local a = require("lua.author")
local count = 5000
local fields, definitions = {},{}
local subject, n = a.arg("subject"),a.arg("n")
for i=1,10 do table.insert(fields,{"field"..i,"int",0}) end

local function shape(i)
    return "field"..(i%10+1), math.floor(i/10)%10+1,math.floor(i/100)%10,math.floor(i/1000)
end

for i=0,count-1 do
    local key,scale,offset,threshold = shape(i)
    local expression = a.add(a.mul(n,scale),offset)
    local nextValue = a.get(subject,key)
    definitions[i+1]=D.command("effect."..i,"subject:ref n:int",{
        a.when(a.lt(threshold,n),{a.set(subject,key,a.add(nextValue,expression))}),
        a.emit("Tested",subject,nextValue),
    },"int",nextValue)
end
definitions[#definitions+1]=D.fact("Tested","subject:ref value:int")
local s=S.open(arg[1],{entities={{id=1},{id=2}},fields=fields,definitions=definitions})
local expected={{},{}}
for i=0,count-1 do
    local key,scale,offset,threshold=shape(i)
    local target = math.floor(i/7)%2+1
    local amount = i%6
    local v=expected[target][key] or 0
    if amount>threshold then v=v+amount*scale+offset end
    expected[target][key]=v
    assert(s:submit(1,"effect."..i,{target,amount})==v)
    local finish=s:entry(s:size())
    assert(finish.kind=="finish" and finish.after==v and finish.revision==i+1)
end
assert(s:revision()==count)
for id,t in ipairs(expected) do
    for k,v in pairs(t) do assert(s:get(id,k)==v) end
end
local bytes=s:save()
assert(s:restore(bytes):save()==bytes)
print(count,"synthetic definitions invoked",s:size(),"journal rows")
