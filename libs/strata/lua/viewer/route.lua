-- Share one explicit public mapping between a Strata command, its
-- presentation and selection. Unlisted arguments stay on the host.
local Targets = require("lua.standard.targets.request")
local View = require("lua.viewer.view")
local boundary = require("lua.authoring.arguments")
local function name(value)
    assert(type(value)=="string" and value~="","expected a route field name")
    return value
end

local function mapping(spec)
    local fields,inputs,references = {},{},{}
    local used = {}
    for role in pairs(spec) do
        assert(role=="source" or role=="target" or role=="choice","unknown route role "..tostring(role))
    end
    local function add(role,value)
        if type(value)=="string" then value = {input=value} end
        assert(type(value)=="table","expected a mapping for "..role)
        for key in pairs(value) do
            assert(key=="input" or key=="as" or key=="reference","unknown route field "..tostring(key))
        end
        assert(value.reference==nil or type(value.reference)=="boolean","expected a boolean reference flag")
        local key = name(value.input)
        assert(not used[key],"duplicate input "..key)
        used[key] = true
        local public = name(value.as or key)
        assert(not inputs[public],"duplicate public field "..public)
        inputs[public],fields[role] = key,public
        if value.reference then references[#references+1] = public end
    end
    add("source",spec.source)
    add("target",spec.target)
    if spec.choice~=nil then add("choice",spec.choice) end
    return fields,inputs,references
end

-- These are complete proposals. The viewer still probes each command,
-- including guards that depend on its effects.
local function candidates(route,session,spec,source,target,choice)
    assert(type(spec.sources)=="function","expected a source selector")
    assert(spec.targets,"expected a target query")
    if choice then assert(type(spec.choices)=="function","expected a choice selector")
    else assert(spec.choices==nil,"route has no choice input") end
    return function(view,actor)
        local inputs = {
            {name=source,values=function() return spec.sources(session,actor,view) end},
            {name=target,query=spec.targets},
        }
        if choice then
            inputs[3] = {name=choice,values=function(args)
                return spec.choices(session,actor,args[1],args[2],view)
            end}
        end
        return Targets.discover(session,actor,inputs,function(values) return route:offer(values) end)
    end
end

local function routeFor(command)
    name(command)
    return boundary.call(command,function(spec)
        local fields,inputs,references = mapping(spec)
        fields.command = command
        local route = {}
        function route:project(values)
            local data = {}
            for public,key in pairs(inputs) do
                assert(values[key]~=nil,command.." missing "..key)
                data[public] = values[key]
            end
            return data
        end
        function route:offer(values)
            local args = {}
            for key,value in pairs(values) do args[key] = value end
            return {command=command,args=args,data=self:project(args),references=references}
        end
        function route:candidates(session,selectors)
            return candidates(self,session,selectors,inputs[fields.source],inputs[fields.target],inputs[fields.choice])
        end
        function route:history(key,event,extend)
            return View.history(self,references,key,event,extend)
        end
        function route:fields()
            return require("lua.symbol").snapshot(fields)
        end
        return boundary.exports(command..":",route,true)
    end)
end

return boundary.call("S.Route",routeFor)
