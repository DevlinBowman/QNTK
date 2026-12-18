-- Entity picks, consent and named alternatives carry their own input contracts.
-- Link each distinct prompt once and share its procedure across callers.
local a=require("lua.author")
local D=require("lua.standard.definition")
local Symbol=require("lua.symbol")
local sequence=require("lua.sequence")
local P={}

local function operation(kind,prompt)
    assert(type(prompt)=="string" and prompt:match("^[%w_]+$"),"invalid choice name")
    return kind.."."..prompt
end

local function call(kind,prompt,...)
    local request=a.invoke(operation(kind,prompt),...)
    request.selection={kind=kind,prompt=prompt}
    return request
end

function P.pick(prompt,items,chooser)
    if chooser then return call("ChooseFor",prompt,items,chooser) end
    return call("Choose",prompt,items)
end

function P.may(prompt,steps,chooser)
    local test=chooser and call("MayFor",prompt,chooser) or call("May",prompt)
    return a.when(test,steps)
end

-- One named option runs in the caller's lexical scope. Only the prompt
-- procedure is shared, so branches can reference the caller's own subjects.
function P.options(prompt,options,chooser)
    local kind=chooser and "OptionsFor" or "Options"
    local request=chooser and call(kind,prompt,chooser) or call(kind,prompt)
    local key=operation(kind,prompt)
    local ids,seen={},{}
    local body={a.let(key,request)}
    assert(type(options)=="table" and #options>0,"expected options")
    for i,option in ipairs(sequence(options,"options")) do
        for key in pairs(option) do assert(key=="id" or key=="effects","unexpected option field") end
        local id=option.id
        assert(type(id)=="string" and id:match("^[%w_]+$") and not seen[id],"invalid option id")
        assert(type(option.effects)=="table","missing option effects")
        ids[i],seen[id]=id,true
        body[#body+1]=a.when(a.eq(a.var(key),i),sequence(option.effects,"option effects"))
    end
    request.selection.options=ids
    return a.when(true,body)
end

local function consistent(left,right)
    if not left or not right then return left==right end
    if #left~=#right then return false end
    for i,id in ipairs(left) do if right[i]~=id then return false end end
    return true
end

function P.link(graph,owner,request,site)
    local info=request.selection
    local kind=info.kind
    assert(kind=="Choose" or kind=="ChooseFor" or kind=="May" or kind=="MayFor" or kind=="Options" or kind=="OptionsFor","unknown choice kind")
    local name=operation(kind,info.prompt)
    assert(name==request.name,"inconsistent choice declaration")
    local entry=graph.selections[name]
    if not entry then
        local symbol=Symbol.define("Action",name,{prompt=info.prompt,choice=kind})
        entry={declaration=symbol,prompt=info.prompt,kind=kind,options=info.options}
        graph.selections[name]=entry
    end
    assert(consistent(entry.options,info.options),"conflicting option ids for "..name)
    graph:use(owner,site,entry.declaration)
    return {kind=kind,prompt=info.prompt}
end

function P.compile(entry,policy)
    local Selection=require("lua.standard.selection")
    local explicit=entry.kind=="ChooseFor" or entry.kind=="MayFor" or entry.kind=="OptionsFor"
    local chooser=explicit and a.arg("chooser") or policy.chooser or a.controller()
    local params=explicit and "chooser:ref" or ""
    local steps={}
    if explicit and policy.participant then
        steps[1]=a.require_available(a.invoke(policy.participant,chooser),"expected a "..policy.participant.name)
    end
    if entry.kind=="Choose" or entry.kind=="ChooseFor" then
        return Selection.define(entry.declaration,{
            params=explicit and "options:list chooser:ref" or "options:list",
            items=a.arg("options"),prompt=entry.prompt,requires=steps,
            chooser=chooser,public=policy.public,
        })
    end
    if entry.options then
        local name=entry.declaration.name
        local receipt=name..".selected"
        local selected=a.var("selected")
        steps[#steps+1]=a.let("selected",a.prompt(name,chooser,1,#entry.options))
        steps[#steps+1]=a.emit(receipt,a.work_of(a.anchor()),chooser,selected)
        local def=D.procedure(entry.declaration,params,steps,"int",selected)
        local record={mode="options",prompt=entry.prompt,options=entry.options,receipt=receipt,latest=name..".latest"}
        return {records={Selection={[name]=record}},definitions={
            D.fact(receipt,"work:event offeredTo:ref selected:int"),
            D.query(record.latest,"work:event","event",a.history_by(receipt,"work",a.arg("work"))),
            policy.public and D.export(def) or def,
        }}
    end
    for _,step in ipairs(Selection.confirm(entry.prompt,chooser,"accepted")) do steps[#steps+1]=step end
    local def=D.procedure(entry.declaration,params,steps,"bool",a.var("accepted"))
    return {definitions={policy.public and D.export(def) or def}}
end

return P
