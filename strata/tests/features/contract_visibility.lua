-- Expansion can reveal a reference retained from an earlier view. A cached
-- preview must agree with newly advertised routes without publishing future ids.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local bind=require("lua.viewer")
local one,two=a.ref(1),a.ref(2)
local s=require("lua.strata").open(arg[1],{
    entities={{id=1},{id=2},{id=3}},fields={{"shown","bool",true}},
    definitions={
        D.command("Hide","",{a.set(one,"shown",false)}),
        D.command("Show","",{a.set(one,"shown",true)}),
        D.command("Blocked","",{a.guard(false,"denied")}),
        D.query("Roster","other:ref","list",a.list(one,a.arg("other"))),
        D.query("Who","item:ref","ref",a.arg("item")),
    },
})
local view={version=1,kind="view"}
local forecasts=0
local function expand()
    return {{command="Show",reference=true,data=2}}
end
local surface={disclosure="legal",
    public={[1]="self"},
    fields={{key="visible",project=function(session)
        if session:get(1,"shown")==1 then return {other=2} end
        return {}
    end,publish=function(value,ref) value.other=ref(value.other) end}},
    candidates=function()
        return {
            {command="Show",expand=expand,direct=true},
            {command="Hide",preview=false},
            {command="Blocked",data={seat=1},references={"seat"}},
        }
    end,
    feedback={Blocked={Blocked={denied="locked"}}},
    preview={{key="other",scalar="Who",args={2}},{key="roster",scalar="Roster",args={2}},
        {key="count",project=function() forecasts=forecasts+1 return forecasts end}},
    present=function(data) data.presented=true end,
}
local endpoint=bind(s,1,surface)
local opening=endpoint(view)
local token=opening.view.visible.other
C.equal("viewer-local",type(token),"string")
C.equal("mapped feedback",opening.blocked[1].reason,"locked")
C.equal("public identity",opening.blocked[1].data.seat,"self")
C.equal("direct expansion",opening.routes[1].direct,true)
local _,reason=endpoint{version=1,kind="preview",revision=0,route=opening.routes[2].route}
C.equal("preview availability",opening.routes[2].preview,false)
C.equal("preview policy",reason,"preview unavailable")
assert(endpoint{version=1,kind="submit",id="hide",revision=0,route=opening.routes[2].route})
local hidden=endpoint(view)
C.equal("concealed",hidden.view.visible.other,nil)
local before=s:save()
local request={version=1,kind="preview",revision=1,route=hidden.routes[1].route}
local forecast=assert(endpoint(request))
C.equal("temporary reference",forecast.view.other~=token,true)
C.equal("preview list",forecast.view.roster[2],forecast.view.other)
C.equal("preview presentation",forecast.view.presented,true)
C.equal("cache populated",endpoint(request).view.count,1)
local page=endpoint{version=1,kind="choices",revision=1,route=request.route}
C.equal("retained identity",page.routes[1].data,token)
local nextView=endpoint(request).view
C.equal("expanded preview identity",nextView.other,token)
C.equal("expanded preview recomputed",nextView.count,2)
C.unchanged("visibility isolation",s,before)
request.kind,request.id="submit","show"
assert(endpoint(request))
C.equal("restored identity",endpoint(view).view.visible.other,token)
C.recover(s)
