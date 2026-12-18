-- Read active contributors and their recipients from the same relation.
-- A disabled projection must not leak either side, even after restore.
local S=require("lua.standard")
local a=require("lua.author")
local T=S.Timing
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local one,two=a.ref(1),a.ref(2)
local standing=T.define{activation=T.State,execution=T.Maintained,lifetime=T.WhileApplicable}
local event=T.define{activation=T.Event,execution=T.Queued,interruption=T.Open,ordering=T.ControllerOrder}
C.rejects("only requested timing",T.define,{activation=T.State,execution=T.Maintained,
    lifetime=T.WhileApplicable,params="item:ref"})
C.rejects("missing or duplicate capture fact",T.events,"Invalid",{},{channels={{profile=event}}})
for _,params in ipairs({"key:int","capture:ref","n:int n:int"}) do
    C.rejects("reserved or duplicate field",T.channel,"Invalid",event,{params=params})
end
local channel=T.channel("Start",event,{fact="Announced"})
C.equal("custom channel",channel.fact,"Announced")
C.equal("empty payload",#channel.fields,0)
local spec={
    params="active:bool",active=a.arg("active"),sources=a.list(one,two),
    members=function() return a.list(two,one) end,
    applies=function(item,source) return a.both(a.eq(item,two),a.eq(source,one)) end,
}
local expire=S.Time.expiration("Fade",{event="Tick",field="enabled",value=true,since="start",
    apply=function(pool) return {a.each(pool,"due",{a.set(a.var("due"),"enabled",false)})} end})
local timer=S.Time.schedule("Bell",{event="Tick",countField="bellCount"})
C.equal("named count",timer.records.Schedule.Bell.count,"bellCount")
local book=S.compose({entities={{id=1,enabled=true},{id=2}},
    fields={{"enabled","bool",false},{"start","event",0}},
    definitions={
        T.sources("From",standing,spec),T.members("To",standing,spec),
        D.fact("Tick",""),D.command("Pass","",{a.emit("Tick")}),
    }},expire)
local s=require("lua.strata").open(arg[1],book)
C.list("contributors",s:query_items(1,"From",{1}),{1})
C.list("recipients",s:query_items(1,"To",{1}),{2})
C.list("bucket",s:query_items(1,"Fade.pending",{}),{1})
C.command(s,1,"Pass",{})
s=C.recover(s)
C.list("expired",s:query_items(1,"Fade.pending",{}),{})
for _,name in ipairs({"From","To"}) do C.list("inactive "..name,s:query_items(1,name,{0}),{}) end
