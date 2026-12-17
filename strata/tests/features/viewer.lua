-- Ensure viewer routes, answers and speculative results cannot expose or mutate the trusted session.
local a = require("lua.author")
local D = require("lua.standard.definition")
local S = require("lua.strata")
local bind = require("lua.viewer")
local s = S.open(arg[1],{
    entities={{id=1},{id=2}},fields={{"value","int",0},{"private","int",7}},
    expose={value="*",private="self"},definitions={
        D.query("Seats","","list",a.entities()),
        D.query("Mine","seat:ref","bool",a.eq(a.actor(),a.arg("seat"))),
        D.command("Pick","",{
            a.guard(a.eq(a.actor(),a.ref(1)),"wrong player"),
            a.set(a.actor(),"value",a.prompt("amount",a.ref(2),1,3)),
        }),
    },
})
local surface = {disclosure="legal",fields={{key="ownNumber",entity=1,field="private"},{key="value",entity=1,field="value"}},
    preview={{key="value",entity=1,field="value"}}}
surface.fields[#surface.fields+1]={key="seats",query="Seats",fields={},describe=function(_,read,query)
    return {private=read("private"),mine=query("Mine")}
end}
local fields={{entity=1,field="private"},{entity=1,field="value"},{entity=9,field="private"},
    {entity=2,field="private"},{entity=1,field="unknown"}}
for actor=1,2 do
    local values=s:project_many(actor,fields)
    for i,field in ipairs(fields) do
        assert(values[i]==s:project(actor,field.entity,field.field))
    end
    assert(values[2]==0 and not values[3] and not values[5])
end
local projections,forks=0,0
local fork=s.fork
function s:fork()
    forks=forks+1
    return fork(self)
end
local context={device=1}
surface.requestContext=function(session,actor,offer)
    assert(session==s and actor==2 and offer.name=="amount")
    return context
end
surface.contextReferences={"device"}
surface.preview[#surface.preview+1]={key="meter",project=function(branch,actor)
    projections=projections+1
    return {reading=branch:get(1,"value")}
end}
local counts=0
surface.candidates=function()
    return {{command="Pick",data={base=2},present=function(data)
        counts=counts+1
        data.price=data.base+1
        return data
    end}}
end
local x,y = bind(s,1,surface),bind(s,2,surface)
local read = {version=1,kind="view"}
local offered = x(read)
assert(#offered.routes==1 and #y(read).routes==0)
local seats=offered.view.seats
assert(seats[1].details.private==7 and seats[1].details.mine==1)
assert(not seats[2].details.private and seats[2].details.mine==0)
assert(not y(read).view.seats[1].details.private and y(read).view.seats[2].details.private==7)
assert(not y(read).view.ownNumber and offered.view.ownNumber==7)
assert(counts==1 and offered.routes[1].data.price==3)
offered.routes[1].data.price=-1
assert(x(read).routes[1].data.price==3 and counts==1)
offered.view.ownNumber=777
assert(x(read).view.ownNumber==7)
local m = {version=1,kind="submit",revision=0,id="1",route=offered.routes[1].route}
assert(not y(m))
assert(x(m).revision==1 and x(m).revision==1)
assert(not x(read).request)
local request = y(read).request
assert(s:pending(2).event and request.event==nil)
assert(type(request.context.device)=="string" and context.device==1)
request.context.device="bad"
assert(y(read).request.context.device~="bad")
local response = {version=1,kind="preview",revision=1,answer=request.id,value=3}
assert(not x(response))
assert(forks==0)
local untouched=s:save()
local preview=y(response)
assert(preview.view.value==3 and s:get(1,"value")==0)
preview.view.meter.reading=77
response.value=2
assert(y(response).view.value==2)
response.value=3
for i=1,1000 do assert(y(response).view.meter.reading==3) end
assert(projections==2 and s:save()==untouched)
assert(not y{version=1,kind="preview",revision=1,answer=request.id,value=4})
assert(forks==2)
response.kind,response.id="submit","1"
assert(y(response).revision==2)
assert(not y{version=1,kind="preview",revision=1,answer=request.id,value=3})
assert(not y(read).request)
response.value=1
assert(not y(response) and s:get(1,"value")==3)
