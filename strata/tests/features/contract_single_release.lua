-- A lone subscribed event has no publication siblings. Delay delivery
-- until its settlement completes, even if the batch emits no public facts.
local a=require("lua.author")
local D=require("lua.standard.definition")
local S=require("lua.standard")
local T=S.Timing
local C=require("tests.contracts.check")
local root=a.ref(1)
local function clear(id) return {a.set(id,"dirty",false)} end
local cleanup=S.Settlement.define("Clean",{
    scope=root,on={{event="Mark",subject=root}},watch={"dirty"},
    consequence={when=function(id) return a.get(id,"dirty") end,
        treatments={{name="Reset",where=function() return true end,apply=clear}}},
})
local book=S.compose({entities={{id=1}},fields={{"dirty","bool",false}},
    routes={D.route("Sensor",1,"Enabled")},definitions={
        D.query("Enabled","","bool",true),D.fact("Mark",""),D.fact("Delivered",""),
        D.command("Single","",{a.set(root,"dirty",true),a.emit("Mark")}),
        D.command("Silent","",{cleanup.batch{
            subjects=a.list(root),commit={a.set(root,"dirty",true)},
            apply=function(due) return {a.each(due,"x",clear(a.var("x")))} end,
        }}),
    },
},cleanup)
local channel={
    profile=T.define{activation=T.Event,execution=T.Immediate,interruption=T.Exclusive,ordering=T.Stable},
    listeners={{event="Mark",name="Listen",family="Sensor",subject=root,
        members=function() return a.list(root) end,controller=function() return root end,
        key=function() return 1 end,arguments=function() return {} end}},
    fact="Captured",deliver=function() return {
        a.guard(a.negate(a.get(root,"dirty")),"delivered early"),a.emit("Delivered"),
    } end,
}
local events=T.events("Send",book,{scope=root,settlement=cleanup,channels={channel}})
local s=require("lua.strata").open(arg[1],S.compose(book,events))
C.command(s,1,"Silent",{})
C.equal("silent cleanup",s:get(1,"dirty"),0)
C.equal("no listeners",#s:events("Delivered"),0)
C.command(s,1,"Single",{})
C.equal("one delivery",#s:events("Delivered"),1)
C.equal("tail cleared",s:get(1,"Send.tail"),0)
C.recover(s)
