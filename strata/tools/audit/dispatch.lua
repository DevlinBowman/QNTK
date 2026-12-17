-- Measure cold selection across a large typed family separately from application
-- work, startup cost and memoized repeat calls. Every selected result is checked.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local count=50000
local book={entities={{id=1}},routes={},definitions={
    D.query("Weighted","key:int","int",a.dispatch("Metric",a.arg("key"),2)),
}}
local start=os.clock()
for i=1,count do
    local name="Weight."..i
    book.routes[i]=D.route("Metric",i,name)
    book.definitions[i+1]=D.query(name,"n:int","int",a.mul(i,a.arg("n")))
end
local s=S.open(assert(arg[1],"supply the native library"),book)
local compiled=os.clock()
for i=1,count do
    local key=(i*1399)%count+1
    assert(s:query(1,"Weighted",{key})==2*key)
end
local elapsed=os.clock()-compiled
assert(s:size()==0 and s:lookup_stats().evaluated==count)
print(("Verified %d distinct targets in %.3f CPU seconds, setup %.3f seconds"):format(count,elapsed,compiled-start))
