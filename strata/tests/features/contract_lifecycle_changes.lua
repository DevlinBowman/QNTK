-- Compare the journal's net membership changes with known live sets.
-- A physical history cut, failed input or sibling branch must not move the boundary.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local engine=require("lua.strata")
local one,two,three,four=a.ref(1),a.ref(2),a.ref(3),a.ref(4)
local since=a.arg("since")
local function book(mode)
    local history={mode=mode}
    if mode~="inspection" then
        history.periods={day={begins="Open",ends="Close"}}
        history.limits={Scratch="day"}
        history.collections="published"
    end
    return {history=history,entities={{id=1},{id=2},{id=3},{id=4}},
        fields={{"mid","event",0},{"end","event",0}},definitions={
            D.query("Arrivals","since:event","list",a.created_since(since)),
            D.query("Departures","since:event","list",a.retired_since(since)),
            D.fact("Open",""),D.fact("Scratch",""),D.fact("Close",""),
            D.command("Start","",{
                a.emit("Open"),a.emit("Scratch"),a.discard(a.create()),
                a.set(one,"mid",a.cursor()),a.retire(four),
                a.let("brief",a.create()),a.retire(a.var("brief")),
                a.discard(a.create()),a.retire(two),a.set(one,"end",a.cursor()),
            }),
            D.command("Cut","",{a.emit("Close")}),
            D.command("Fail","",{a.retire(three),a.discard(a.create()),a.guard(false,"rollback")}),
            D.command("Replace","member:ref",{a.retire(a.arg("member")),a.discard(a.create())}),
        }}
end

local function expect(s,cut,created,retired)
    C.list("arrivals",s:query_items(1,"Arrivals",{cut}),created)
    C.list("departures",s:query_items(1,"Departures",{cut}),retired)
end

local function initial(s)
    expect(s,0,{5,7},{2,4})
    expect(s,s:get(1,"mid"),{7},{2,4})
    expect(s,s:get(1,"end"),{},{})
end

local function recover(s,mode)
    if mode~="gameplay" then return C.recover(s) end
    local saved=s:save()
    local restored=s:restore(saved)
    C.unchanged("restore",restored,saved)
    return restored
end

for _,mode in ipairs({"inspection","replay","gameplay"}) do
    local s=engine.open(arg[1],book(mode))
    expect(s,0,{},{})
    C.command(s,1,"Start",{})
    initial(s)
    local branch=s:fork()
    C.command(s,1,"Fail",{},"rollback")
    initial(s)
    C.command(s,1,"Cut",{})
    if mode~="inspection" then C.equal("expired fact",#s:events("Scratch"),0) end
    initial(s)
    s=recover(s,mode)
    initial(s)
    C.command(s,1,"Replace",{5})
    expect(s,0,{7,8},{2,4})
    expect(s,s:get(1,"mid"),{7,8},{2,4,5})
    expect(recover(s,mode),s:get(1,"end"),{8},{5})
    initial(branch)
    C.command(branch,1,"Replace",{3})
    expect(branch,0,{5,7,8},{2,3,4})
    expect(s,0,{7,8},{2,4})
end
