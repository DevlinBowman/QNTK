-- Invalid combinations must fail at the declaration boundary that owns
-- them, before they reach query compilation or request publication.
local S=require("lua.standard")
local Q=S.Selection
local a=require("lua.author")
local define=S.Symbols.define
local member=define("Concept","Member")
local pool=Q.filter("All",define("Query","Roster",{result=member}))
local function rejects(reason,fn,...)
    local ok,why=pcall(fn,...)
    assert(not ok and tostring(why):find(reason,1,true),tostring(why))
end

local function choices()
    rejects("invalid choice name",Q.pick,1,a.empty())
    rejects("expected options",Q.options,"choose",1)
    for _,id in ipairs({false,"not valid"}) do
        rejects("invalid option id",Q.options,"choose",{{id=id,effects={}}})
    end
    rejects("invalid Select",Q.from,pool,1)
    rejects("choose a range",Q.from,pool,"many",{minimum=0,count=1})
    rejects("expected an ordered relationship",Q.filter,"Bad",pool,{via=member})
    rejects("expected entity items",Q.define,"Bad",{matches=true})
    rejects("expected entity items",Q.define,"Bad",{kind="jobs"})
    rejects("choose a range",Q.define,"Bad",{mode="order",items=a.empty(),minimum=1})
    rejects("source order requires",Q.define,"Bad",{items=a.empty(),chooser=a.actor(),order="source"})
    rejects("choose a range",Q.define,"Bad",{items=a.empty(),minimum=0,count=1})
    rejects("source order requires",Q.define,"Bad",{items=a.empty(),chooser=a.actor(),mode="order",order="source"})
    for _,spec in ipairs({{chooser=a.actor()},{prompt="x"},{forced=false}}) do
        spec.items,spec.mode=a.empty(),"sample"
        rejects("a sample has no chooser",Q.define,"Bad",spec)
    end
end

local function pending()
    local job=define("Concept","Job",{identity="event"})
    local domain=S.Pending.domain(job)
    local selector=domain:selector("Jobs")
    rejects("expected an occurrence",S.Pending.domain,{})
    rejects("invalid controller filter",domain.selector,domain,"Bad",{controller=false})
    rejects("invalid pending filter",S.Pending.domain,job,{filters={false}})
    rejects("reserved or duplicate",S.Pending.domain,job,{group="count"})
    rejects("use named work filters",Q.candidates,selector,{},a.actor())
    rejects("invalid pending selection mode",Q.candidates,selector,{mode="all"})
    for _,spec in ipairs({{mode="sample"},{count=1},{reveal=true}}) do
        spec.kind="work"
        rejects("invalid work selection",Q.define,"Bad",spec)
    end
    for _,spec in ipairs({{items=a.empty()},{minimum=0}}) do
        spec.kind="work"
        rejects("select one pending occurrence",Q.define,"Bad",spec)
    end
end

local function retarget()
    local row={key=1,proc="Job",plan={},field="targets"}
    local spec={key=function() return 1 end,entries={row}}
    rejects("already supplies field",Q.Retarget.define,"Bad",spec)
    row.field,row.valid=nil,function() return true end
    rejects("already supplies field",Q.Retarget.define,"Bad",spec)
    for _,key in ipairs({"1",0,1.5}) do
        row.key=key
        rejects("expected positive binding key",Q.Retarget.define,"Bad",spec)
    end
end
choices()
pending()
retarget()
