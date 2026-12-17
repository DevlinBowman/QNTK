-- Check bounded host reads on an interleaved action log. The full count must
-- survive truncation, forks and restores without publishing unrelated facts.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.strata")
local s=S.open(arg[1],{entities={{id=1}},definitions={
    D.fact("Incoming",""),D.fact("Internal",""),D.fact("Outgoing",""),
    D.command("Ship","",{
        a.emit("Incoming"),a.emit("Internal"),a.emit("Outgoing"),
    }),
    D.command("Fill","",{a.times(1000,{a.emit("Incoming")})}),
}})
local names={"Outgoing","Incoming","Outgoing"}
local function check(reader,limit,expected,through)
    local before=reader:size()
    local rows,total=reader:recent(names,limit,through)
    assert(total==expected and #rows==math.min(limit,total))
    for i,handle in ipairs(rows) do
        local ordinal=total-#rows+i
        local row=reader:entry(reader:position(handle))
        assert(row.name==(ordinal%2==1 and "Incoming" or "Outgoing"))
    end
    assert(reader:size()==before)
end
check(s,2,0)
assert(s:submit(1,"Ship",{}))
local first=s:event()
assert(s:submit(1,"Ship",{}))
check(s,0,4)
check(s,3,4)
check(s,5,2,first)
check(s,5,0,0)
check(s:restore(s:save()),3,4)
check(s:replay(),3,4)
assert(not pcall(s.recent,s,{"Missing"},1))
assert(not pcall(s.recent,s,{},1))
assert(not pcall(s.recent,s,{false},1))
assert(not pcall(s.recent,s,{"Incoming\0Other"},1))
assert(not pcall(s.recent,s,names,-1))
assert(not pcall(s.recent,s,names,1,1))
local branch=s:fork()
for _=1,66 do assert(branch:submit(1,"Fill",{})) end
local tail,total=branch:recent(names,24)
assert(#tail==24 and total==66004)
assert(not pcall(branch.events,branch,"Incoming"))
local after=branch:events("Incoming",tail[1])
assert(#after==23 and after[23]==tail[24])
check(s,4,4)
