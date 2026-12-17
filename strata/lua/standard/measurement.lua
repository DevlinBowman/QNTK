-- Sum the same scoped facts as a captured action. Apply the optional
-- participant restriction only after the engine has selected the occurrences.
local sequence=require("lua.sequence")
local D=require("lua.standard.definition")
local a=require("lua.author")
local Symbol=require("lua.symbol")
local consequences=require("lua.standard.consequences")
local adapters=require("lua.standard.outcome_adapters")
local M={}

function M.measure(call,event,subject)
    if call.op=="drop" then call=call.inputs[1] end
    assert(call.op=="call" and (type(event)=="string" or Symbol.is(event)),
        "expected an action and a public occurrence")
    assert(subject==nil or type(subject)=="string","expected a named subject argument")
    return {op="measure",name=event,member=subject,inputs={call}}
end

local function collect(spec)
    local receipt,position=a.var("measure.receipt"),a.var("measure.fact")
    local amount=a.event_arg(spec.event,position,spec.quantity)
    local add=a.assign("measure.sum",a.add(a.var("measure.sum"),amount))
    if spec.target then
        local subject=a.event_arg(spec.event,position,spec.target)
        add=a.when(a.eq(subject,a.arg(spec.subject)),{add})
    end
    return a.results(spec.action.name,"measure.receipt",a.anchor(),a.cursor(),{
        a.each(a.outcomes(spec.event,receipt),"measure.fact",{add}),
    })
end

local function measure(index,node,inputs)
    local call=adapters.invocation(index,inputs,"expected one measured call")
    local spec=consequences.resolve(index,call.name,node.name,node.member)
    local filter=node.member and "by."..node.member or "total"
    local action,event=spec.action.name,spec.event
    local name=table.concat({"Measured",#action,action,#event,event,filter},".")
    local body={a.let("measure.sum",0),adapters.call(spec.action),collect(spec)}
    return D.procedure(name,spec.action.params,body,"int",a.var("measure.sum")),call.inputs
end

-- Copy only changed paths. Game-specific edits can transform the ordinary
-- inner call before installation and the original author data stays reusable.
local function rewrite(list,lower)
    if not list then return end
    local result=list
    for i,token in ipairs(sequence(list,"ability expressions")) do
        if type(token)=="table" then
            local inputs,steps=rewrite(token.inputs,lower),rewrite(token.steps,lower)
            local changed=token
            local create=token.op=="measure" and measure or adapters.handlers[token.op]
            if create then
                changed=lower(create,token,inputs)
            elseif inputs~=token.inputs or steps~=token.steps then
                changed={}
                for k,v in pairs(token) do changed[k]=v end
                changed.inputs,changed.steps=inputs,steps
            end
            if token~=changed then
                if result==list then
                    result={}
                    for j,v in pairs(list) do result[j]=v end
                end
                result[i]=changed
            end
        end
    end
    return result
end

function M.compiler(book,definitions)
    local index
    local function lower(create,node,inputs)
        index=index or consequences.index(book)
        local definition,args=create(index,node,inputs)
        local name=definition.name
        local existing=index.definitions[name]
        if existing then
            assert(existing.measurement,"reserved measurement name "..name)
        else
            local def=D.export(definition)
            def.measurement=true
            definitions[#definitions+1]=def
            index.definitions[name]=def
        end
        return a.invoke(name,unpack(args))
    end
    return function(body) return rewrite(body,lower) end
end
return M
