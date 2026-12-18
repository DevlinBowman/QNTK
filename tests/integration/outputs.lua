-- A parent can combine results without restating the child's output schema.
-- Dropping an instruction must fail even when no parameter led to it.
local Q = require("qntk")
local S = require("lua.standard.symbols")
local D = require("lua.standard.definition")
local a = require("lua.author")
local lib = arg[1]
local Work = Q.Action "Work" {}
local Job = Q.Concept "Job" {steps=Q.Parameter.many(Work.check)}
local function policy(build)
    local Deliver = Work:define "Deliver" {build=build}
    return Job "Dispatch" {steps={Deliver {}}}
end

local job = policy(function(_,allowed)
    local guard = a.guard(allowed,"not permitted")
    return {checks={guard,guard},payload={write=a.set(a.actor(),"score",7)},metadata={zero=0,flag=false}}
end)

local function assemble(part)
    assert(part.metadata.zero==0 and part.metadata.flag==false)
    return {preflight=part.checks,commit=a.when(true,{part.payload.write})}
end

local function compose(owner,context,parent)
    local graph = S.catalog()
    local parts = Work:compose(owner,"steps",context,graph:scope(owner),parent)
    local function publish(body,compact)
        local command = D.command("Send","",body)
        command.declaration = owner
        if compact then command.reduction={body=compact} end
        return graph:compile {entities={{id=1},{id=2}},fields={{"score","int",0}},definitions={command}}
    end
    return parts[1],publish
end

local function rejects(phase,parameter,fn)
    local ok,issues = Q.strata.check(lib,fn)
    assert(not ok and #issues==1)
    local row = issues[1]
    assert(row.phase==phase and row.parameter==parameter,row.message)
    assert(row.application.owner==job.id and row.application.site=="steps.1",row.message)
    assert(row.application.definition=="Action.Deliver",row.message)
    return row
end

rejects("assemble","output.checks.1",function()
    compose(job,false,function(part) return part.payload.write end)
end)
rejects("assemble","output.checks.2",function()
    compose(job,false,function(part)
        part.checks[2]=part.checks[1]
        return assemble(part)
    end)
end)
rejects("assemble","output.payload.write",function()
    compose(job,false,function(part)
        return {checks=part.checks,write=a.set(a.actor(),"score",7)}
    end)
end)
rejects("publish","result.checks.1",function()
    local part,publish = compose(job,false)
    return publish({part.payload.write})
end)
rejects("publish","result.extra",function()
    local part,publish = compose(job,true,function(p)
        local result = assemble(p)
        result.extra = a.guard(false,"parent refuses")
        return result
    end)
    return publish({part.preflight[1],part.preflight[2],part.commit})
end)
rejects("publish","output.checks.2",function()
    local p,publish = compose(job,false,assemble)
    return publish({p.preflight[1],p.preflight[1],p.commit})
end)
local compact = rejects("publish","output.checks.2",function()
    local p,publish = compose(job,false,assemble)
    return publish({p.preflight[1],p.preflight[2],p.commit},{p.preflight[1],p.commit,a.finish()})
end)
assert(compact.message:find("compact Send",1,true))

-- Two different scopes can use exactly the same owner, declaration and site.
local forbidden,publish = compose(job,false,assemble)
local permitted = compose(job,true,assemble)
local ok,problem = pcall(publish,{permitted.preflight[1],permitted.preflight[2],permitted.commit})
assert(not ok and tostring(problem):find("foreign",1,true))
forbidden.preflight[1].inputs={true}
forbidden.preflight[1].applicationFields=permitted.preflight[2].applicationFields
local changed = rejects("publish","output.checks.1",function()
    return publish({forbidden.preflight[1],forbidden.preflight[2],forbidden.commit})
end)
assert(changed.cause:find("changed linked declaration instruction",1,true))

-- Lua would otherwise discard the second return before inspection.
rejects("build",nil,function()
    compose(policy(function() return a.set(a.actor(),"score",7),a.guard(false,"lost") end))
end)
rejects("assemble",nil,function()
    compose(job,true,function(p) return p,p.checks end)
end)

local function exercise(mode)
    local p,install = compose(job,a.eq(a.actor(),a.ref(1)),assemble)
    local steps = {p.preflight[1],p.preflight[2],p.commit}
    local compactSteps = {a.when(true,steps),a.finish()}
    local base = install(steps,compactSteps)
    local book = D.compose(base,{definitions={D.procedure("Extra","",{})}})
    book.history={mode=mode}
    local s = Q.strata.open(lib,book)
    local before = s:save()
    local accepted,why = s:submit(2,"Send",{})
    assert(not accepted and why=="not permitted" and before==s:save())
    assert(s:submit(1,"Send",{}) and s:get(1,"score")==7)
    assert(s:restore(s:save()):get(1,"score")==7)
    assert(s:replay():get(1,"score")==7)
end
exercise("inspection")
exercise("replay")
print("Composed outputs survived wrapping, compact compilation, republishing, restore and replay")
