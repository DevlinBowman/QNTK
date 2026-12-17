-- Treat event-argument indexes as derived state. Aborted writes, forecasts and
-- alternate histories must never leave aliases to the original branch's evidence.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local id,n=a.arg("who"),a.arg("n")
local defs={
    D.fact("Score","who:id n:int"),
    D.command("Record","who:id n:int",{a.emit("Score",id,n),a.guard(a.lt(0,n),"positive only")}),
    D.query("Person","who:id n:int","event",a.history_by("Score","who",id,n)),
    D.query("Count","who:id since:event","int",a.count_by("Score","who",id,a.arg("since"))),
    D.query("Value","n:int","event",a.history_by("Score","n",n)),
    D.query("Completion","who:id","event",a.history_by("Record","who",id)),
    D.query("Scored","entry:event","bool",a.is_event("Score",a.arg("entry"))),
}
local book={definitions=defs,entities={{id=1},{id=2}}}
local s=S.open(arg[1],book)
assert(s:submit(1,"Record",{1,8}) and s:submit(1,"Record",{2,9}) and s:submit(1,"Record",{1,10}))
local entries=s:events("Score")
local function verify(game)
    assert(game:query(1,"Count",{1,0})==2 and game:query(1,"Count",{2,0})==1)
    assert(game:query(1,"Count",{1,entries[1]})==1 and game:query(1,"Count",{1,entries[3]})==0)
    assert(game:query(1,"Person",{1,1})==entries[3])
    assert(game:query(1,"Person",{1,2})==entries[1])
    assert(game:query(1,"Person",{1,0})==0 and game:query(1,"Person",{1,3})==0)
    assert(game:query(1,"Value",{9})==entries[2] and game:query(1,"Value",{0})==0)
    assert(game:query(1,"Completion",{2})==game:events("Record")[2])
    assert(game:query(1,"Scored",{entries[1]})==1)
    assert(game:query(1,"Scored",{game:events("Record")[1]})==0 and game:query(1,"Scored",{0})==0)
end
local before=s:save()
assert(not s:submit(1,"Record",{1,0}))
assert(s:probe(1,{{command="Record",args={1,12}}})[1].status=="allowed")
verify(s)
verify(s:restore(before))
verify(s:replay())
local branch=s:replay(3)
assert(branch:query(1,"Count",{1,0})==1)
assert(branch:query(1,"Person",{1,1})==entries[1] and branch:query(1,"Value",{10})==0)
assert(branch:submit(1,"Record",{2,10}) and branch:query(1,"Value",{10})~=entries[3])
assert(s:save()==before)
for _,expr in ipairs({a.history_by("Score","n",a.ref(1)),a.history_by("Score","missing",1),
        a.history_by("Group","items",a.empty())}) do
    local invalid=D.compose(book,{definitions={
        D.fact("Group","items:list"),D.query("Wrong","","event",expr),
    }})
    assert(not pcall(S.open,arg[1],invalid))
end
