-- Malformed values at the host boundary must not be truncated to a
-- different valid argument or become part of an otherwise replayable save.
local engine=require("lua.strata")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local rejects=C.rejects
local function record(value)
    return engine.open(arg[1],{entities={{id=1}},definitions={},records={Test={Input=value}}})
end
rejects("plain finite record",record,12)
rejects("plain finite record",record,setmetatable({},{}))
local nested={}
local leaf=nested
for i=1,64 do leaf.child={} leaf=leaf.child end
rejects("plain finite record",record,nested)
for _,n in ipairs({-2147483649,2147483648,0.25}) do rejects("int32",record,{value=n}) end
local s=engine.open(arg[1],{entities={{id=1}},definitions={
    D.query("Echo","n:int","int",a.arg("n")),D.fact("Done",""),
}})
local saved=s:save()
local progress=require("lua.progress")
local function assess(change)
    local evidence={revision=s:revision(),terminal=false,automatic=0,wakeups=0,viable=0}
    for k,v in pairs(change) do evidence[k]=v end
    return progress.assess(s,evidence)
end
C.equal("no evidence",progress.assess(s,nil),nil)
C.equal("automatic progress",assess({automatic=1}),nil)
C.equal("stale progress",assess({revision=s:revision()+1}),nil)
C.equal("future progress",assess({wakeups=1}),nil)
C.equal("missing request",assess({request=3,chooser=1}),nil)
for _,n in ipairs({-2147483649,2147483648,0.25}) do
    rejects("signed 32-bit integer",s.query,s,1,"Echo",{n})
end
for _,n in ipairs({-2147483648,2147483647}) do C.equal("signed bounds",s:query(1,"Echo",{n}),n) end
rejects("expected event names",s.recent,s,{},1)
rejects("expected event names",s.recent,s,"Done",1)
rejects("invalid event limit",s.recent,s,{"Done"},"1")
rejects("signed 32-bit integer",s.query,s,1,"Echo",{"2"})
rejects("expected a position key",s.explore,s,function() return {terminal=true} end,{key=function() return {} end})
rejects("expected a Strata expression",a.lower,{"?"})
for _,page in ipairs({"1",0,1.5}) do rejects("invalid reference page",S.Symbols.usersPage,s,"Echo",page) end
for _,n in ipairs({-1,1.5,65537}) do rejects("invalid event limit",s.recent,s,{"Done"},n) end
rejects("invalid checkpoint size",s.restore_from,s,function() error("unexpected read") end,"32")
rejects("expected a position key",s.explore,s,function() return {terminal=true} end,{key=function() return 0/0 end})
rejects("unknown route disclosure",require("lua.viewer"),s,1,{disclosure="sometimes"})
rejects("expected a Strata expression",a.lower,{{}})
rejects("expected a declared constant",a.constant,{},1)
rejects("invalid symbol kind",S.Symbols.define,1,"X")
rejects("stable symbol name",S.Symbols.define,"Concept",false)
rejects("invalid binding name",S.Symbols.binding,2,S.Symbols.define("Concept","X"))
C.unchanged("host failures",s,saved)
C.recover(s)
