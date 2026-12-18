-- An authored use retains its identity whether it delegates, writes inline
-- or contributes several operations in one iteration of a suspended command.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Session=require("lua.strata")
local Ship=S.Symbols.define("Operation","Ship")

local function add()
    return a.set(a.actor(),"score",a.add(a.get(a.actor(),"score"),1))
end

local function book(build,assemble,mode)
    local Work=S.Action "Work" {}
    local Carry=Work:define "Carry" {build=build}
    local Job=S.Concept "Job" {steps=S.Parameter.many(Work.check)}
    local job=Job "Delivery" {steps={Carry{},Carry{}}}
    local graph=S.Symbols.catalog()
    local parts=Work:compose(job,"steps",{},graph:scope(job))
    local run=D.scope(D.command("Run","pick:int",assemble(parts)),"chain")
    run.declaration=job
    local definitions={
        run,D.procedure(Ship,"",{add()}),
        D.query("Packet","event:event","event",a.packet_of(a.arg("event"))),
        D.interrupt("Interrupt","",{add()}),
    }
    return graph:compile{entities={{id=1}},fields={{"score","int",0}},
        history={mode=mode},definitions=definitions}
end

local function verify(s,expected)
    local openings={}
    for i=1,s:size() do
        if s:entry(i).kind=="write" then
            local event=s:event(i)
            local packet=s:packet_of(event)
            assert(packet==s:query(1,"Packet",{event}))
            assert(packet==s:ancestry(event).packet)
            if packet~=0 then
                local app=s:occurrence(packet).application
                assert(app.owner=="Concept.Delivery" and app.definition=="Action.Carry")
                assert(app.role=="steps" and app.site==expected)
                assert(s:packet_of(packet)==packet and s:context(event).chain~=0)
            end
            openings[#openings+1]=packet
        end
    end
    assert(s:packet_of(0)==0 and not pcall(s.packet_of,s,1))
    return openings
end

local function choose(parts)
    local function branch(n)
        return a.when(a.eq(a.arg("pick"),n),{parts[n]})
    end
    return {branch(1),branch(2)}
end

local function single(build,kind,mode)
    local spec=book(build,choose,mode)
    for pick=0,2 do
        local s=Session.open(arg[1],spec)
        assert(s:submit(1,"Run",{pick}))
        for _,host in ipairs({s,s:restore(s:save()),s:replay()}) do
            local ids=verify(host,"steps."..pick)
            if pick==0 then
                assert(#ids==0 and host:get(1,"score")==0)
            else
                assert(#ids==1 and host:occurrence(ids[1]).kind==kind)
                assert(host:get(1,"score")==1)
            end
        end
    end
end

local function pair()
    return {a.invoke(Ship),a.invoke(Ship)}
end

local function repeatPair(parts)
    return {a.when(false,parts[1]),a.times(2,parts[2])}
end

local function twice(parts)
    local pair=parts[2]
    return {a.when(false,parts[1]),pair[1],pair[2],pair[1],pair[2]}
end

local function repeated(mode,assemble)
    local s=Session.open(arg[1],book(pair,assemble,mode))
    assert(s:submit(1,"Run",{2}))
    for _,host in ipairs({s,s:restore(s:save()),s:replay()}) do
        local ids=verify(host,"steps.2")
        assert(#ids==4 and ids[1]==ids[2] and ids[3]==ids[4] and ids[1]~=ids[3])
        for i,event in ipairs(host:events("Ship")) do
            assert(host:occurrence(event).application.site=="steps.2")
            assert(host:packet_of(event)==ids[i])
        end
    end
end

local function veto()
    local function stop() return {add(),a.veto(a.id(a.actor()),"blocked")} end
    local s=Session.open(arg[1],book(stop,repeatPair,"inspection"))
    s:submit(1,"Run",{2})
    for _,host in ipairs({s,s:restore(s:save()),s:replay()}) do
        local endRow=host:event(host:size())
        assert(host:occurrence(endRow).kind=="veto")
        local id=host:packet_of(endRow)
        assert(id~=0 and host:occurrence(id).application.site=="steps.2")
    end
end

local function paused()
    return {add(),a.guard(a.eq(a.prompt("accept",a.actor(),0,1),1),"declined"),add()}
end

local function suspend()
    local s=Session.open(arg[1],book(paused,repeatPair,"inspection"))
    local initial=s:save()
    assert(s:probe(1,{{command="Run",args={2}}})[1].status=="waiting" and s:save()==initial)
    assert(s:submit(1,"Run",{2}))
    local first=verify(s,"steps.2")[1]
    assert(s:submit(1,"Interrupt",{}))
    local bytes=s:save()
    s=s:restore(bytes)
    assert(not s:answer(1,s:pending(1),0) and s:save()==bytes)
    assert(s:answer(1,s:pending(1),1))
    assert(s:answer(1,s:pending(1),1))
    for _,host in ipairs({s,s:restore(s:save()),s:replay()}) do
        local ids=verify(host,"steps.2")
        assert(#ids==5 and ids[2]==0 and ids[1]==first and ids[3]==first)
        assert(ids[4]~=first and ids[4]==ids[5])
    end
end

-- A body nested inside an operand still executes ordinary statements.
local function collect(build,mode)
    local function assemble(parts)
        local items=a.list(a.ref(1),a.ref(1))
        return {a.when(false,{parts[1]}),
            a.let("effects",a.collect_events(items,"item",{parts[2]},a.empty_events()))}
    end
    local s=Session.open(arg[1],book(build,assemble,mode))
    assert(s:submit(1,"Run",{2}))
    for _,host in ipairs({s,s:restore(s:save()),s:replay()}) do
        local ids=verify(host,"steps.2")
        assert(host:get(1,"score")==2 and #ids==2 and ids[1]~=0 and ids[2]~=0 and ids[1]~=ids[2])
    end
end

local function ship() return a.invoke(Ship) end
local C=require("tests.contracts.check")
local function unsupported(build,extra)
    local function assemble(parts)
        return {a.when(false,{parts[1]}),parts[2],extra(parts[1])}
    end
    Session.open(arg[1],book(build,assemble,"inspection"))
end
C.rejects("reserved compiler instruction packet",unsupported,add,function()
    return {op="packet",name="steps.1",steps={add()}}
end)
C.rejects("unverified application link",unsupported,ship,function(skipped)
    local call=ship()
    call.sourceUse=skipped.sourceUse
    return call
end)

for _,mode in ipairs({"inspection","replay"}) do
    single(add,"packet",mode)
    single(ship,"begin",mode)
    collect(add,mode)
    collect(ship,mode)
    repeated(mode,repeatPair)
    repeated(mode,twice)
end
suspend()
veto()
