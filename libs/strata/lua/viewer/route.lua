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
        assert(role=="source" or role=="target" or role=="choice" or role=="choices","unknown route role "..tostring(role))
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
        inputs[public] = key
        if value.reference then references[#references+1] = public end
        return public
    end
    fields.source = add("source",spec.source)
    fields.target = add("target",spec.target)
    if spec.choices~=nil then
        assert(spec.choice==nil,"use either choice or choices")
        fields.choices = {}
        for i,value in ipairs(require("lua.sequence")(spec.choices,"choice fields")) do
            fields.choices[i] = add(i,value)
        end
        assert(#fields.choices>0,"expected choice fields")
    elseif spec.choice~=nil then fields.choice = add("choice",spec.choice) end
    return fields,inputs,references
end

-- These are complete proposals. The viewer still probes each command,
-- including guards that depend on its effects.
local function candidates(route,session,spec,fields,mapping)
    assert(type(spec.sources)=="function","expected a source selector")
    assert(spec.targets,"expected a target query")
    local choices = fields.choices or {fields.choice}
    local selectors = {}
    if fields.choices and type(spec.choices)=="table" then
        local expected = {}
        for _,key in ipairs(choices) do expected[key]=true end
        for key in pairs(spec.choices) do assert(expected[key],"unknown choice selector "..tostring(key)) end
    end
    if #choices==0 then assert(spec.choices==nil,"route has no choice input") end
    for i,key in ipairs(choices) do
        local fn = spec.choices
        if fields.choices then fn = type(fn)=="table" and fn[key] end
        assert(type(fn)=="function","expected a choice selector for "..key)
        selectors[i] = fn
    end
    return function(view,actor)
        local inputs = {
            {name=mapping[fields.source],values=function() return spec.sources(session,actor,view) end},
            {name=mapping[fields.target],query=spec.targets},
        }
        for i,key in ipairs(choices) do
            local selectValue = selectors[i]
            inputs[#inputs+1] = {name=mapping[key],values=function(args)
                if fields.choice then return selectValue(session,actor,args[1],args[2],view) end
                return selectValue(session,actor,args[1],args[2],view,args)
            end}
        end
        return Targets.discover(session,actor,inputs,function(values) return route:offer(values) end)
    end
end

local function routeFor(command)
    local action
    if require("lua.symbol").is(command,"Action") then
        action=command
        assert(action.domain,action.id.." has no finite domains")
        command=action.name
    end
    name(command)
    return boundary.call(command,function(spec)
        local fields,inputs,references = mapping(spec)
        if action then
            local known={}
            for _,slot in ipairs(action.domain) do known[slot.name]=true end
            for _,key in pairs(inputs) do assert(known[key],command.." unknown route input "..key) end
        end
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
            if action then
                assert(selectors==nil,command.." derives its inputs from the action")
                return function(_,actor)
                    return Targets.discover(session,actor,action,function(values) return self:offer(values) end)
                end
            end
            return candidates(self,session,selectors,fields,inputs)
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
