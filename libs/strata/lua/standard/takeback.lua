-- Declare the local changes an action may leave behind. The native journal
-- decides whether the attempted takeback stayed inside those bounds.
local sequence=require("lua.sequence")
local a=require("lua.author")
local S=require("lua.symbol")
local unpackValues=table.unpack or rawget(_G,"unpack")
local M={}

local function names(values)
    local set={}
    for _,value in ipairs(sequence(values or {},"takeback names")) do set[S.name(value)]=true end
    return set
end

local function bind(record,change,index)
    for _,kind in ipairs({"fields","orders"}) do
        for _,field in ipairs(sequence(change[kind] or {},"takeback fields")) do
            local key=S.name(field)
            assert(not record.fields[key] and not record.orders[key],"ambiguous takeback field "..key)
            record[kind][key]=index
        end
    end
end

function M.scope(name,spec)
    local record={commands=names(spec.commands),facts=names(spec.facts),fields={},orders={}}
    local subjects={}
    for index,change in ipairs(sequence(spec.changes,"takeback changes")) do
        subjects[index]=assert(change.subject,"missing takeback subject")
        bind(record,change,index)
    end
    local scope={takebacks={[name]=record}}
    local function attempt(command,inverse)
        command=S.name(command)
        assert(record.commands[command],"unknown takeback command "..command)
        return {op="takeback",member=name,name=command,value=inverse and 1 or 0,
                inputs={a.history(command),unpackValues(subjects)}}
    end

    function scope:undo(command)
        return attempt(command,false)
    end

    -- A reverse gesture can still be an ordinary action if the window closed.
    function scope:inverse(command,keys,checks)
        command=S.name(command)
        local match
        for _,key in ipairs(sequence(keys,"inverse components")) do
            local test=a.eq(a.arg(key),a.sub(0,a.last(command,key)))
            match=match and a.both(match,test) or test
        end
        local steps={unpackValues(sequence(checks or {},"inverse checks"))}
        steps[#steps+1]=attempt(command,true)
        return a.when(a.is_event(command,a.history(command)),{
            a.when(assert(match,"missing inverse component"),steps),
        })
    end
    return scope
end
return require("lua.authoring.arguments").exports("S.Takeback.",M)
