-- Give rules and host projections the same stage identities and procedures
-- as the compiled clock. Only manual continuations can be advanced directly.
local a=require("lua.author")

return function(clock,index)
    local function stage(name)
        return assert(clock.stages[name],"unknown clock stage "..tostring(name))
    end
    function clock.code(name) return stage(name).code end
    function clock.stageName(code)
        return assert(index[tostring(code)],"unknown clock code "..tostring(code)).name
    end
    function clock.contains(group,name)
        assert(clock.records[clock.name..".groups"][group],"unknown clock group "..tostring(group))
        return stage(name).groups[group]==true
    end
    function clock.enter(name)
        local enter=assert(stage(name).enter,"stage has no incoming edge")
        return a.invoke(enter)
    end
    function clock.at(name) return a.invoke(stage(name).at) end
    function clock.advance(name)
        local manual=assert(stage(name).manual,"expected manual stage")
        return a.invoke(manual)
    end
    function clock.destination(name,fallback)
        assert(fallback~=nil,"supply an inactive stage code")
        local operation=assert(stage(name).destination,"stage has no continuation plan")
        return a.invoke(operation,fallback)
    end
    return clock
end
