-- Compare 512 seeded commands with a separate two-account model. Check rejection, rollback, reads, replay and recovery.
local S = require("lua.strata")
local D = require("lua.standard.definition")
local a = require("lua.author")
local from, to, n = a.actor(),a.arg("to"),a.arg("n")
local function value(id) return a.get(id,"units") end
local spec = {
    entities={{id=1},{id=2}},
    fields={{"units","int",40}},
    definitions={
        D.command("Transfer","to:ref n:int fail:bool",{
            a.guard(a.negate(a.eq(from,to)),"same account"),
            a.guard(a.both(a.lt(0,n),a.negate(a.lt(value(from),n))),"unavailable"),
            a.batch({
                a.set(from,"units",a.sub(value(from),n)),
                a.set(to,"units",a.add(value(to),n)),
            }),
            a.guard(a.negate(a.arg("fail")),"late failure"),
        }),
    },
}
local pick = require("tests.contracts.trace").random(171)
local model = {40,40}
local s = S.open(arg[1],spec)
local revisions = 0
local log = {[0]=40}
for i=1,512 do
    local source,destination=pick(2)+1,pick(2)+1
    local amount,fail=pick(22)-2,pick(5)==0
    local ok = source~=destination and amount>0 and model[source]>=amount and not fail
    local size = s:size()
    local result=s:submit(source,"Transfer",{destination,amount,fail})
    assert((result~=nil)==ok)
    if ok then
        revisions=revisions+1
        model[source]=model[source]-amount
        model[destination]=model[destination]+amount
        log[revisions]=model[1]
    else assert(s:size()==size) end
    assert(s:revision()==revisions and s:get(1,"units")==model[1] and s:get(2,"units")==model[2])
    if i%41==0 then s=s:restore(s:save()) end
end
for i=1,s:size() do
    local e = s:entry(i)
    local rev = e.kind=="begin" and e.revision-1 or e.revision
    assert(s:get(1,"units",i)==log[rev] and s:get(2,"units",i)==80-log[rev])
end
assert(s:save()==s:replay():save())
print(revisions,"accepted",512-revisions,"rejected")
