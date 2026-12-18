-- Enroll reactions once per timing and signal. Eligibility and admission
-- dispatch share one key and the standard event scheduler owns delivery.
local a=require("lua.author")
local D=require("lua.standard.definition")
local inputs=require("lua.inputs")
local channel=require("lua.standard.timing.reactions.channel")
local sequence=require("lua.sequence")
local Scheduler={}

local function stream(self,timing)
    if self.streams[timing] then return self.streams[timing] end
    local spec=self.spec
    local profile=assert(spec.profiles[timing],"unknown event timing "..timing)
    local entry=channel(timing,profile,{
        params=spec.params,
        open=spec.open and function(cause) return spec.open(profile,cause) end,
    })
    self.streams[timing]=entry
    self.channels[#self.channels+1]=entry
    return entry
end

local function subscribe(self,timing,event)
    local entry=stream(self,timing)
    local family=timing.."."..event
    local installed=self.listeners[family]
    if installed then
        assert(installed==entry,"ambiguous signal "..family)
        return entry,family
    end
    local function eligible(key,values)
        return a.dispatch(family,key,unpack(inputs.pack(self.fields,values,"eligibility field")))
    end
    local listeners=self.spec.listen(event,timing,{family=family,eligible=eligible})
    assert(#listeners>0,"missing listeners for "..family)
    for _,listener in ipairs(sequence(listeners,"signal listeners")) do
        entry:listen(listener)
    end
    self.listeners[family]=entry
    return entry,family
end

function Scheduler:bind(timing,event,key,procedure,condition,admit)
    local entry,family=subscribe(self,timing,event)
    local query=procedure..".eligible"
    local steps=type(admit)=="function" and admit(query) or admit
    entry:route(key,procedure..".admit",steps)
    local fragment=self.fragment
    table.insert(fragment.definitions,D.query(query,self.spec.eligible,"bool",condition))
    table.insert(fragment.routes,D.route(family,key,query))
end

function Scheduler:finish(book,extra)
    local spec=self.spec
    if #self.channels==0 then return self.fragment end
    local events=self.timing.events(self.name,book,{
        scope=spec.scope,settlement=spec.settlement,active=spec.active,limit=spec.limit,channels=self.channels,
    })
    return D.compose(self.fragment,events,self.timing.library({}),extra and extra() or {})
end

return function(timing,name,spec)
    return setmetatable({timing=timing,name=name,spec=spec,fields=D.parameters(spec.eligible),
        fragment={definitions={},routes={}},channels={},streams={},listeners={}}, {__index=Scheduler})
end
