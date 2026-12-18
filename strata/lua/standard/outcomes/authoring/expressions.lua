-- Compose actions using a named completion. Builders run at authoring time
-- and leave only ordinary data in the program, including inside nested loops.
local a=require("lua.author")
local Symbol=require("lua.symbol")
local M={}
local Call,Rows,Row={},{},{}
Call.__index,Rows.__index,Row.__index=Call,Rows,Row

function M.measure(call,event,subject)
    if call.op=="drop" then call=call.inputs[1] end
    assert(call.op=="call" and (type(event)=="string" or Symbol.is(event)),
        "expected an action and a public occurrence")
    assert(subject==nil or type(subject)=="string","expected a named subject argument")
    return {op="measure",name=event,member=subject,inputs={call}}
end

function M.capture(key,call)
    if call.op=="drop" then call=call.inputs[1] end
    assert(call.op=="call","expected one action call")
    return setmetatable({key=key,call=call},Call)
end

function Call:run()
    return a.let(self.key,{op="capture_action",inputs={self.call}})
end

function Call:result()
    return {op="captured_result",name=self.call.name,inputs={a.var(self.key)}}
end

function Call:outcomes(event,options)
    options=options or {}
    for key in pairs(options) do assert(key=="distinct" or key=="distinctRole","unknown outcome option "..key) end
    assert(not (options.distinct and options.distinctRole),"expected a single distinct key")
    local items={op="captured_facts",name=self.call.name,member=event,
        distinct=options.distinct,distinctRole=options.distinctRole,inputs={a.var(self.key)}}
    return setmetatable({event=event,items=items},Rows)
end

-- A supplied event (such as a trigger cause) and a captured outcome
-- expose exactly the same public roles and fields.
function M.occurrence(event,position)
    assert(type(position)=="table" and position.op,"expected an event expression")
    return setmetatable({event=event,position=position},Row)
end

local function row(event,key)
    return M.occurrence(event,a.var(key))
end

-- Execute this action once per input and retain its contributions in a
-- single outer local. A later use of the returned rows cannot repeat the calls.
function Call:collect(event,items,iterator)
    local rows=self:outcomes(event)
    local list=a.collect_events(items,iterator,{self:run()},rows.items)
    return a.let(self.key,list),setmetatable({event=event,items=a.var(self.key)},Rows)
end

function Rows:group(options)
    return require("lua.standard.outcomes.authoring.groups").new(self,options,row)
end

function Rows:join(other,options)
    return self:group(options):join(other,options)
end

function Row:field(name)
    return {op="outcome_field",name=self.event,member=name,inputs={self.position}}
end

function Row:role(role)
    return {op="outcome_role",name=self.event,member=role,inputs={self.position}}
end

function Rows:where(key,predicate)
    local items=a.filter(self.items,key,predicate(row(self.event,key)))
    return setmetatable({event=self.event,items=items},Rows)
end

function Rows:count() return a.count(self.items) end

function Rows:refs(key,select)
    return a.map_refs(self.items,key,select(row(self.event,key)))
end

function Rows:each(key,body)
    local steps,why=body(row(self.event,key))
    if not steps then return nil,why or "missing outcome steps" end
    return a.each(self.items,key,steps)
end

-- Return the binding step and a reusable view of that local. Re-reading
-- the view neither runs the action nor evaluates the filter a second time.
function Rows:bind(key,items)
    return a.let(key,items or self.items),setmetatable({event=self.event,items=a.var(key)},Rows)
end
return M
