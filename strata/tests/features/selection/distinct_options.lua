-- Compare the native matching projection with independent enumeration over
-- every three-slot combination of four candidates, including a reserved item.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local function pool(key) return a.get(a.arg(key),"members") end
local function options(reserved)
    return a.distinct_options(reserved,pool("first"),pool("second"),pool("third"))
end
local params="first:ref second:ref third:ref"
local fixture=require("tests.contracts.pools")
local pools=fixture.pools
local game={fields=fixture.fields,entities=fixture.entities,definitions={
    fixture.setup,
    D.query("Open",params,"list",options(a.empty())),
    D.query("Reserved",params,"list",options(a.list(a.ref(2)))),
}}
local function expect(i,j,k,excluded)
    local out,seen={},{}
    for _,x in ipairs(pools[i]) do
        for _,y in ipairs(pools[j]) do
            for _,z in ipairs(pools[k]) do
                if not seen[x] and x~=y and y~=z and x~=z and x~=excluded and y~=excluded and z~=excluded then
                    out[#out+1]=x
                    seen[x]=true
                end
            end
        end
    end
    return table.concat(out,",")
end
local s=S.open(arg[1],game)
assert(s:submit(1,"Setup",{}))
local before=s:save()
for i=1,16 do for j=1,16 do for k=1,16 do
    local function compare(name,excluded)
        local actual=s:query_items(1,name,{i,j,k})
        assert(table.concat(actual,",")==expect(i,j,k,excluded),table.concat({i,j,k,name},":"))
    end
    compare("Open")
    compare("Reserved",2)
end end end
assert(s:save()==before)
