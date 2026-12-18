-- Contrast ordinary and adversarial queries without treating current limits
-- as required behavior. Each probe has a positive control on the same API.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local open=require("lua.strata").open
local viewer=require("lua.viewer")
local lib=assert(arg[1],"expected Strata library")

-- The game chooses whether a legal route is itself observable. A field
-- mask alone cannot make a full-state legality decision safe to disclose.
local function options(flag,disclosure)
    local s=open(lib,{
        entities={{id=1},{id=2,eligible=flag}},
        fields={{"eligible","bool",false}},expose={eligible="self"},
        definitions={
            D.query("Offer","","bool",true),
            D.command("Challenge","",{a.guard(a.get(a.ref(2),"eligible"),"unavailable")}),
        },
    })
    local before=s:save()
    local route={command="Challenge"}
    local endpoint=viewer(s,1,{disclosure=disclosure,fields={},candidates=function() return {route} end})
    local result=endpoint({version=1,kind="view"})
    assert(not s:project(1,2,"eligible") and s:save()==before)
    return #result.routes
end

local function spans()
    local H=S.History
    local previous=H.previous("Begin","End")
    local test=H.occurred({event="Mark",by="unit",during=previous},a.ref(1))
    local s=open(lib,{entities={{id=1}},definitions={
        D.fact("Begin",""),D.fact("End","opening:event"),D.fact("Mark","unit:ref"),
        D.command("Enter","",{},"event",a.publish("Begin")),
        D.command("Exit","opening:event",{a.emit("End",a.arg("opening"))}),
        D.command("Touch","",{a.emit("Mark",a.ref(1))}),
        D.query("ByName","","bool",test),
        D.query("ByLink","","bool",H.occurred({event="Mark",by="unit",
            during=H.previous("Begin","End","opening")},a.ref(1))),
    }})
    local outer=assert(s:submit(1,"Enter",{}))
    assert(s:submit(1,"Touch",{}))
    local flat=s:fork()
    assert(flat:submit(1,"Exit",{outer}) and flat:query(1,"ByName",{})==1)
    local inner=assert(s:submit(1,"Enter",{}))
    assert(s:submit(1,"Exit",{inner}) and s:submit(1,"Exit",{outer}))
    -- At this checkpoint the last close is the end of the tested interval.
    local before=s:save()
    local named,linked=s:query(1,"ByName",{}),s:query(1,"ByLink",{})
    assert(named==0 and linked==1 and before==s:save())
    print("nested interval, by name / explicit opening",named,linked)
end

local function conditions()
    local defs=S.Definitions()
    local x=defs:field("active","bool",true)
    local function declare(op)
        return S.Condition.define("Available",{where=function(read) return op(read(x),true) end})
    end
    assert(declare(a.both))
    local ok,reason=pcall(declare,a.and_then)
    assert(ok,reason)
    print("historical condition, eager / short-circuit",true,ok)
end

local function cache()
    local s=open(lib,{entities={{id=1},{id=2}},fields={{"x","int",0}},definitions={
        D.query("Value","","bool",a.eq(a.get(a.ref(1),"x"),0)),
        D.command("Unrelated","",{a.set(a.ref(2),"x",1)}),
    }})
    local function read()
        assert(s:probe(1,{{query="Value",args={}}})[1].ok)
        return s:lookup_stats().evaluated
    end
    local first,again=read(),read()
    assert(s:submit(1,"Unrelated",{}))
    local retained=s:lookup_stats().retained
    print("cache cold / warm evaluations, retained after unrelated write",first,again,retained)
    assert(s:query(1,"Value",{})==1)
end

assert(options(false)==1 and options(true)==1)
print("route counts, default",options(false),options(true))
print("route counts, public legality",options(false,"legal"),options(true,"legal"))
spans()
conditions()
cache()
