-- Guard setup-time expansion results at the point of use. The producer
-- selects the fields it owns and keeps its recording function private.
local S=require("lua.symbol")

local difference=require("lua.symbol.difference")

return function(label,project,preserveCopies)
    local records=preserveCopies and S.snapshotRecords() or setmetatable({},{__mode="k"})
    local function view(value)
        if project then return project(value) end
        return value
    end
    -- A shallow copy may change unowned fields while retaining a shared
    -- application list. Check the full projection even on that path.
    local function record(value,anchor)
        records[value]={output=S.snapshot(view(value))}
        if anchor then records[anchor]=records[value] end
        return value
    end
    -- A transform of an already published input can replay the same pure
    -- constructor. Detach only its new arguments. The caller checks the
    -- returned source against its own publication.
    local function derive(source,build,args)
        local value=build(source,args)
        records[value]={source=source,build=build,args=S.snapshot(args)}
        return value
    end
    local function check(value,anchor,onChange)
        local expected=records[value] or records[anchor]
        if not expected then return false end
        local output=expected.output
        if expected.build then output=view(expected.build(expected.source,expected.args)) end
        local path=difference(view(value),output)
        if path then
            local problem="changed "..label..path
            -- A verifier may explain a mismatch using the producer's
            -- original reference. Never let it edit or waive the proof.
            if onChange then onChange(S.snapshot(output),problem) end
            error(problem,0)
        end
        return true,expected.source
    end
    -- A producer can describe the original options using the same anchor
    -- it verified. Only detached data may leave the producer.
    local function original(anchor)
        local expected = records[anchor]
        if expected and expected.output then return S.snapshot(expected.output) end
    end
    return record, check, derive, original
end
