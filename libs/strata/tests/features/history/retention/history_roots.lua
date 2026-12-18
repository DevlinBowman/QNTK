-- Follow reaction and dynamic dispatch edges even for a route never selected by the fixture.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local function game(roots)
    return {entities={{id=1}},history={mode="gameplay",roots=roots},
        fields={{"n","int",0}},routes={D.route("Kinds",1,"First"),D.route("Kinds",2,"Second")},
        definitions={
            D.query("First","","int",a.event_count("Ticket")),
            D.query("Second","","int",a.event_count("Possible")),
            D.query("Excluded","","int",a.event_count("Other")),
            D.query("Quiet","","int",42),
            D.query("Chosen","key:int","int",a.dispatch("Kinds",a.arg("key"))),
            D.fact("Ticket",""),D.fact("Possible",""),D.fact("Other",""),D.fact("React",""),
            D.command("Play","",{a.emit("Other"),a.emit("Ticket"),a.emit("React")}),
            D.command("Disabled","",{}),
        },rules={D.rule("after","Record","React",{a.set(a.actor(),"n",a.invoke("Quiet"))})}}
end
local s=S.open(arg[1],game({"Play","Chosen"}))
local p=s:retention()
assert(p.Quiet.reachable and p.Quiet.transient and p.Other.transient and not p.Excluded.reachable)
assert(p.Second.reachable and not p.Possible.transient and not p.Ticket.transient)
assert(s:submit(1,"Play",{}) and s:get(1,"n")==42 and s:query(1,"Chosen",{1})==1)
assert(not s:submit(1,"Disabled",{}) and not pcall(s.query,s,1,"Excluded",{}))
assert(not pcall(s.replay,s))
local copy=s:restore(s:save())
assert(copy:query(1,"Chosen",{1})==1 and copy:submit(1,"Play",{}))
assert(copy:query(1,"Chosen",{1})==2)
local other=S.open(arg[1],game({"Play","Excluded"}))
assert(not other:retention().Other.transient and not pcall(other.restore,other,s:save()))
