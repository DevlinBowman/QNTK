-- Unobserved nested field reads can skip temporary frames. The same named
-- concepts still publish two distinct calls when executing a command.
local Strata = require("strata")
local S = Strata.Std
local a = S.Author
local D = S.Definitions()
local open = D:field("open","bool",true)
local function marked(item) return a.get(item,open) end
local Available = D:concept("Available",{where=marked})
local Visible = D:concept("Visible",{where=marked})
local subject = a.arg("item")
local both = D:query("Both","item:ref","bool",a.both(Available(subject),Visible(subject)))
local graph = S.Catalog()
D:declare(graph)
local book = graph:compile(S.Compose({
    entities={{id=1},{id=2,open=false}},
    definitions={S.Command("Close","item:ref",{
        a.guard(both(subject),"closed"),a.set(subject,open,false),
    })},
},D:library()))
local s = Strata.open(arg[1],book)
local original = s:save()
assert(s:query(1,both,{1})==1 and s:query(1,both,{2})==0)
assert(not s:submit(1,"Close",{2}) and s:save()==original)
assert(s:submit(1,"Close",{1}))
for _,v in ipairs({s,s:restore(s:save()),s:replay()}) do
    assert(v:query(1,both,{1})==0)
    for _,concept in ipairs({Available,Visible}) do
        assert(S.DescribeSymbol(v,concept.id))
        local events = v:events(concept.name)
        assert(#events==1)
        local finish = v:occurrence(events[1])
        assert(finish.inputs.subject==1 and finish.result==1)
        assert(v:at(events[1],1,open)==1 and v:at(nil,1,open)==0)
        assert(v:occurrence(finish.parent).name==concept.name)
    end
end

-- The outer read can observe the inner call even though the full query
-- rolls back before the host receives its answer.
local function observed()
    local read = S.Query("Read","item:ref","bool",a.get(subject,"open"))
    local report = S.Query("Report","","bool",a.and_then(
        a.invoke("Read",a.actor()),a.eq(a.event_count("Read"),1)))
    local session = Strata.open(arg[1],{
        entities={{id=1}},fields={{"open","bool",true}},definitions={read,report},
    })
    assert(session:query(1,"Report",{})==1 and #session:events("Read")==0)
end
observed()
