-- Collect the identities that changed a local accumulator in one native
-- iteration. A scan cannot turn a nested predicate into a write capability.
local engine=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local items=a.list(a.ref(1),a.ref(2),a.ref(1))
local count=a.var("count")
local function compile(list,steps,key,keep)
    local scan=a.scan(list,"item",key or "count",steps,keep)
    local query={kind="query",name="Collect",params="",result="list",body={
        a.let("count",0),a.let("other",0),a.let("selected",scan),
        a.guard(a.eq(count,a.count(list)),"wrong count"),a.finish(a.var("selected")),
    }}
    return engine.open(arg[1],{entities={{id=1},{id=2}},definitions={query,D.fact("Denied","")}})
end

local add=a.assign("count",a.add(count,1))
for _,list in ipairs({items,a.empty()}) do
    local s=compile(list,{add},"count",a.lt(1,count))
    local expected=list==items and "2,1" or ""
    assert(table.concat(s:query_items(1,"Collect",{}),",")==expected)
end
local function rejected(steps,key,reason)
    local ok,why=pcall(compile,items,steps,key,true)
    assert(not ok and why:find(reason,1,true),tostring(why))
end
rejected({a.assign("other",1)},"count","not an assignable local")
rejected({add},"absent","expected an enclosing accumulator")
rejected({a.assign("count",true)},"count","operand type mismatch")
rejected({a.emit("Denied")},"count","read only program")
local nested=a.filter(items,"sub",true)
table.insert(nested.steps,1,add)
rejected({a.discard(nested)},"count","not an assignable local")
