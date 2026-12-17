-- Link each closing occurrence to its own opening, even across nested uses of the same event type.
local H=require("lua.standard.history")
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local linked=H.previous("Enter","Leave","opening")
local exact=H.interval(a.arg("start"),a.arg("stop"))
local params="start:event stop:event"
local function occurred(period)
    return H.occurred({event="Mark",by="who",during=period},a.ref(1))
end
local s=S.open(arg[1],{entities={{id=1}},definitions={
    D.fact("Enter",""),D.fact("Leave","opening:event"),D.fact("Mark","who:ref"),
    D.command("Start","",{},"event",a.publish("Enter")),
    D.command("Stop","opening:event",{},"event",a.publish("Leave",a.arg("opening"))),
    D.command("Touch","",{},"event",a.publish("Mark",a.actor())),
    D.query("InLast","","bool",occurred(linked)),D.query("InRange",params,"bool",occurred(exact)),
    H.query("Total","",{event="Mark",during=linked,reduce="count"}),
    H.query("Count",params,{event="Mark",during=exact,reduce="count"}),
}})
assert(s:query(1,"InLast",{})==0 and s:query(1,"Total",{})==0)
local outer=s:submit(1,"Start",{})
local mark=s:submit(1,"Touch",{})
local inner=s:submit(1,"Start",{})
assert(s:submit(1,"Stop",{inner}) and s:query(1,"InLast",{})==0)
local stop=s:submit(1,"Stop",{outer})
assert(s:submit(1,"Touch",{}))
for _,branch in ipairs({s,s:restore(s:save()),s:replay()}) do
    assert(branch:query(1,"InLast",{})==1 and branch:query(1,"Total",{})==1)
    for _,q in ipairs({"Count","InRange"}) do
        assert(branch:query(1,q,{outer,mark})==1 and branch:query(1,q,{mark,stop})==0)
        assert(branch:query(1,q,{stop,outer})==0 and branch:query(1,q,{outer,outer})==0)
    end
end
