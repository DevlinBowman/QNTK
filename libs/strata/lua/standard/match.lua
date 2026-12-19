-- Drive a declared clock to the next external decision inside the current native
-- transaction. The game owns the stage graph, holds and authority to release a gate.
local a=require("lua.author")
local D=require("lua.standard.definition")
local sequence=require("lua.sequence")
local result=require("lua.standard.match.result")
local bind=require("lua.standard.match.bind")
local M={inspect=require("lua.standard.time.clock.inspect"),result=result.define,inspectResult=result.inspect,
    outcomes=result.outcomes}
local states={"setup","ready","input","held","release","complete","automatic"}
local code={}
for index,state in ipairs(states) do code[state]=index end

local function routes(record,stages,spec)
    local result,steps={},{}
    local function add(family,entries)
        for _,entry in ipairs(sequence(entries or {},"match steps")) do
            local stage,procedure=entry[1],entry[2]
            local row=assert(stages[stage],"unknown match stage "..tostring(stage))
            assert(stage~=spec.terminal,"terminal stage cannot advance")
            assert(not row.manual and not steps[stage],"duplicate continuation for "..stage)
            assert(type(procedure)=="string","missing match procedure")
            if family=="automatic" then record.hasAutomatic=true else record.hasRelease=true end
            steps[stage]={procedure=procedure,policy=family}
            result[#result+1]=D.route(record[family],row.code,procedure)
        end
    end
    local ordered={}
    for name,row in pairs(stages) do
        if row.automatic or row.released then ordered[#ordered+1]=name end
    end
    table.sort(ordered,function(x,y) return stages[x].ordinal<stages[y].ordinal end)
    for _,name in ipairs(ordered) do
        local row=stages[name]
        local family=row.automatic and "automatic" or "released"
        add(family,{{name,row[family]}})
    end
    add("automatic",spec.automatic)
    add("released",spec.released)
    record.steps=steps
    return result
end

-- Holds are independent conditions on the current stage. A response window
-- and queued work may both be active, or one may outlive the other.
local function holds(name,record,spec,defs)
    local keys,tests={},{}
    if record.pending then tests[record.pending.hold]=a.invoke(record.pending.busy) end
    if spec.hold~=nil then tests.default=spec.hold end
    for key,test in pairs(spec.holds or {}) do
        assert(type(key)=="string" and key~="" and tests[key]==nil,"invalid match hold")
        tests[key]=test
    end
    for key in pairs(tests) do keys[#keys+1]=key end
    table.sort(keys)
    local any
    record.holds={}
    for _,key in ipairs(keys) do
        local query=name..".hold."..key
        record.holds[key]=query
        defs[#defs+1]=D.query(query,"","bool",tests[key])
        if any==nil then any=tests[key] else any=a.either(any,tests[key]) end
    end
    return any
end

-- Use the same state query for the host and the loop. Avoid evaluating game
-- predicates during setup, terminal cleanup or another player's private choice.
local function status(record,hold,started,terminal)
    local state=a.var("match.state")
    local stage=a.var("match.stage")
    local function mark(test,value) return a.when(test,{a.assign("match.state",value)}) end
    local active={a.let("match.stage",a.invoke(record.clock..".stage"))}
    if record.hasAutomatic then
        active[#active+1]=mark(a.routed(record.automatic,stage),code.automatic)
    end
    if record.hasRelease then
        active[#active+1]=mark(a.routed(record.released,stage),code.release)
    end
    if hold~=nil then active[#active+1]=mark(hold,code.held) end
    return {kind="query",name=record.status,params="",result="int",body={
        a.let("match.state",code.ready),
        mark(a.negate(started),code.setup),mark(terminal,code.complete),mark(a.waiting(),code.input),
        a.when(a.eq(state,code.ready),active),
        a.finish(state),
    }}
end

local function commands(name,record,spec,started,terminal)
    local start={a.guard(a.negate(started),"already started"),a.set(spec.scope,record.started,true)}
    for _,step in ipairs(sequence(spec.open or {},"opening steps")) do start[#start+1]=step end
    local defs={D.command(record.start,"",start)}
    local hold=holds(name,record,spec,defs)
    defs[#defs+1]=status(record,hold,started,terminal)
    local stage=a.invoke(record.clock..".stage")
    if record.hasRelease then
        defs[#defs+1]=D.procedure(record.release,"",{
            a.guard(a.eq(a.invoke(record.status),code.release),"match gate closed"),
            a.dispatch(record.released,stage),
        })
    end
    if not record.hasAutomatic then return defs end
    local due=a.eq(a.invoke(record.status),code.automatic)
    defs[#defs+1]=D.procedure(record.drive,"",{
        a.mandatory({a.stabilize(record.limit,{a.dispatch(record.automatic,stage)},due)}),
    })
    return defs
end

local function checkpoints(record,spec,definitions)
    local known={}
    for _,d in ipairs(definitions) do
        if d.kind=="command" then known[d.name]=true end
    end
    if not spec.resume then return known end
    local selected={[record.start]=true}
    for _,command in ipairs(sequence(spec.resume,"match boundaries")) do
        assert(known[command],"unknown match command "..tostring(command))
        selected[command]=true
    end
    return selected
end

local function boundaries(record,definitions,started,terminal)
    local rules={}
    for _,d in ipairs(definitions) do
        if d.kind=="command" then
            if d.name~=record.start then
                rules[#rules+1]=D.rule("before",record.admission..d.name,d.name,{
                    a.guard(started,"not started"),a.guard(a.negate(terminal),"match complete"),
                })
            end
            if record.hasAutomatic and record.checkpoints[d.name] then
                rules[#rules+1]=D.rule("after",record.drive.."."..d.name,d.name,{
                    a.when(a.eq(a.invoke(record.status),code.automatic),{a.invoke(record.drive)}),
                })
            end
        end
    end
    return rules
end

-- Install once after assembling the gameplay commands. An interrupt resumes
-- its parent frame and never earns a second pass through the command boundary.
function M.install(book,name,input)
    local game,spec=bind(book,input)
    local stages=assert(game.records and game.records[spec.clock],"missing match clock")
    local terminal=assert(stages[spec.terminal],"missing terminal stage")
    if spec.limit~=nil then
        assert(type(spec.limit)=="number" and spec.limit%1==0 and spec.limit>0 and spec.limit<=65536,
            "invalid match step limit")
    end
    local record={
        clock=spec.clock,terminal=spec.terminal,states=states,status=name..".status",
        started=spec.started or name..".started",start=spec.start or name..".start",
        release=name..".release",drive=name..".drive",admission=name..".admit.",
        automatic=name..".automatic",released=name..".released",limit=spec.limit or 65536,
    }
    if spec.pending then
        local pending=assert(game.records.Pending and game.records.Pending[spec.pending],"missing pending work view")
        record.pending={name=spec.pending,busy=pending.busy,priority=pending.priority,hold=pending.hold or "pending"}
    end
    local started=a.get(assert(spec.scope),record.started)
    local complete=a.eq(a.invoke(record.clock..".stage"),terminal.code)
    local fragment={records={Match={[name]=record}},fields={{record.started,"bool",false}}}
    fragment.routes=routes(record,stages,spec)
    fragment.definitions=commands(name,record,spec,started,complete)
    local ending={}
    if spec.result then
        record.result=spec.result.name
        ending=spec.result.build(spec.scope,spec.clock,spec.terminal,terminal.signal)
    end
    local book=D.compose(game,fragment,ending)
    record.checkpoints=checkpoints(record,spec,book.definitions)
    local rules=boundaries(record,book.definitions,started,complete)
    if terminal.returnFrame then
        rules[#rules+1]=D.rule("after",name..".abandon",terminal.signal,{a.invoke(record.clock..".abandon")})
    end
    for _,rule in ipairs(rules) do book.rules[#book.rules+1]=rule end
    return book
end

return require("lua.authoring.arguments").exports("S.Match.",M)
